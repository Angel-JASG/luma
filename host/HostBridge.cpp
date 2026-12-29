#include "HostBridge.hpp"

#include <QCoreApplication>
#include <QDateTime>
#include <QJsonArray>
#include <QDir>
#include <QElapsedTimer>
#include <QJsonDocument>
#include <QJsonObject>
#include <QImageReader>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QUrl>
#include <QTimeZone>
#include <cerrno>
#include <cstdio>
#include <fcntl.h>
#include <signal.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <unistd.h>
#include <iostream>

namespace {

// Sondas de lectura y búsqueda con argumentos validados por programa.
const QStringList ALLOWED_PROGRAMS = {
  QStringLiteral("echo"), QStringLiteral("sleep"), QStringLiteral("jq"),
  QStringLiteral("fd"), QStringLiteral("stat"), QStringLiteral("head"),
  QStringLiteral("identify"), QStringLiteral("pdfinfo"),
  QStringLiteral("ffprobe"), QStringLiteral("curl"),
  QStringLiteral("wl-copy")
};

// Sólo tipos pasivos: sin .desktop, .svg, HTML ni scripts ejecutables.
const QStringList SAFE_OPEN_EXTS = {
  QStringLiteral("pdf"), QStringLiteral("png"), QStringLiteral("jpg"),
  QStringLiteral("jpeg"), QStringLiteral("gif"), QStringLiteral("webp"),
  QStringLiteral("bmp"), QStringLiteral("mp4"), QStringLiteral("mkv"),
  QStringLiteral("webm"), QStringLiteral("mp3"), QStringLiteral("flac"),
  QStringLiteral("ogg"), QStringLiteral("wav"), QStringLiteral("txt"),
  QStringLiteral("md"), QStringLiteral("markdown"), QStringLiteral("csv"),
  QStringLiteral("json"), QStringLiteral("jsonc"), QStringLiteral("log")
};

// Copia de `core/Config.js:FEATURES` en la capa del anfitrión. `core/` queda
// congelado como oráculo para 0.1.4; F1 activa tres features por defecto.
const QStringList ALL_FEATURES = {
  QStringLiteral("files"), QStringLiteral("previews"), QStringLiteral("calc"),
  QStringLiteral("currency"), QStringLiteral("units"), QStringLiteral("time"),
  QStringLiteral("quicklinks"), QStringLiteral("shell"), QStringLiteral("qr"),
  QStringLiteral("color"), QStringLiteral("web"), QStringLiteral("agents"),
  QStringLiteral("system"), QStringLiteral("extensions"), QStringLiteral("commands")
};

const QStringList DEFAULT_FEATURES = {
  QStringLiteral("files"), QStringLiteral("previews"), QStringLiteral("calc")
};

const QStringList ALLOWED_ENV = {
  QStringLiteral("HOME"), QStringLiteral("XDG_CONFIG_HOME"),
  QStringLiteral("XDG_CACHE_HOME"), QStringLiteral("XDG_STATE_HOME"),
  QStringLiteral("XDG_RUNTIME_DIR"), QStringLiteral("XDG_DATA_HOME"),
  QStringLiteral("LANG"), QStringLiteral("LC_ALL")
};

bool hasSymLink(const QString &path) {
  const QStringList parts = path.split(QChar('/'), Qt::SkipEmptyParts);
  QString current = path.startsWith(QChar('/')) ? QStringLiteral("/") : QString();
  for (const QString &part : parts) {
    if (current == QStringLiteral("/")) current += part;
    else if (current.isEmpty()) current = part;
    else current += QChar('/') + part;
    if (QFileInfo(current).isSymLink()) return true;
  }
  return false;
}

QVariantMap fail(const QString &error) {
  return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), error}};
}

bool ownedByUser(const QString &path) {
  const QFileInfo info(path);
  return info.exists() && info.ownerId() == static_cast<uint>(::getuid());
}

bool rootUsable(const QString &root) {
  QString current = QDir::cleanPath(root);
  while (!QFileInfo(current).exists()) {
    const int slash = current.lastIndexOf(QChar('/'));
    if (slash <= 0) return false;
    current = slash == 0 ? QStringLiteral("/") : current.left(slash);
  }
  return ownedByUser(current) && !hasSymLink(current);
}

QProcessEnvironment cleanEnvironment(const QString &home, bool withSession) {
  QProcessEnvironment env;
  env.insert(QStringLiteral("HOME"), home);
  env.insert(QStringLiteral("PATH"), QStringLiteral("/usr/bin:/bin"));
  const QByteArray lang = qgetenv("LANG");
  if (!lang.isEmpty()) env.insert(QStringLiteral("LANG"), QString::fromLocal8Bit(lang));
  const QByteArray lcAll = qgetenv("LC_ALL");
  if (!lcAll.isEmpty()) env.insert(QStringLiteral("LC_ALL"), QString::fromLocal8Bit(lcAll));
  if (withSession) {
    const char *names[] = {
      "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "DBUS_SESSION_BUS_ADDRESS", "XDG_CURRENT_DESKTOP"
    };
    for (const char *name : names) {
      const QByteArray value = qgetenv(name);
      if (!value.isEmpty()) env.insert(QString::fromLatin1(name), QString::fromLocal8Bit(value));
    }
  }
  return env;
}

void killGroup(QProcess &proc) {
  const qint64 pid = proc.processId();
  if (pid > 0) ::kill(-static_cast<pid_t>(pid), SIGKILL);
  proc.kill();
  proc.waitForFinished(1000);
}

bool previewPathOk(const QString &path, const QStringList &roots) {
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return false;
  if (path.contains(QChar('\0')) || path.contains(QChar('\n')) || path.contains(QChar('\r')))
    return false;
  if (hasSymLink(path)) return false;
  const QFileInfo info(path);
  const QString resolved = info.canonicalFilePath();
  const QString target = resolved.isEmpty() ? QDir::cleanPath(path) : resolved;
  for (const QString &root : roots) {
    const QString clean = QDir::cleanPath(root);
    if (!ownedByUser(clean) || hasSymLink(clean)) continue;
    if (target == clean || target.startsWith(clean + QChar('/'))) return true;
  }
  return false;
}

// Recorre los componentes con openat(O_NOFOLLOW) desde "/". Devuelve el fd
// del directorio padre y el nombre de la hoja, o -1 si hay symlink o error.
QString existingOwnedAncestor(const QString &root) {
  QString current = QDir::cleanPath(root);
  const uid_t uid = static_cast<uid_t>(::getuid());
  while (!current.isEmpty()) {
    struct stat st;
    if (::lstat(current.toUtf8().constData(), &st) == 0 && st.st_uid == uid
        && !S_ISLNK(st.st_mode)) return current;
    const int slash = current.lastIndexOf(QChar('/'));
    if (slash <= 0) break;
    current = slash == 0 ? QStringLiteral("/") : current.left(slash);
  }
  return QString();
}

int openVerifiedParent(const QString &path, QString *leaf, bool createDirs,
                       const QString &trustedRoot, const QString &createFrom,
                       const QString &chmodRoot = QString(), bool allowSystemRoot = false) {
  const QString rootClean = QDir::cleanPath(trustedRoot);
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return -1;
  if (path.contains(QChar('\0')) || path.contains(QChar('\n')) || path.contains(QChar('\r')))
    return -1;
  const QStringList parts = path.split(QChar('/'), Qt::SkipEmptyParts);
  if (parts.isEmpty()) return -1;

  int fd = ::open("/", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
  if (fd < 0) return -1;
  QString current;

  for (int i = 0; i < parts.size() - 1; ++i) {
    const QByteArray name = parts[i].toUtf8();
    if (name == "." || name == ".." || name.contains('\0')) { ::close(fd); return -1; }
    current += QChar('/') + parts[i];
    const bool insideRoot = !rootClean.isEmpty()
      && (current == rootClean || current.startsWith(rootClean + QChar('/')));
    int next = ::openat(fd, name.constData(),
                        O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    bool created = false;
    const bool underCreateFrom = !createFrom.isEmpty()
      && (current == createFrom || current.startsWith(createFrom + QChar('/')));
    if (next < 0 && createDirs && underCreateFrom && errno == ENOENT) {
      if (::mkdirat(fd, name.constData(), 0700) == 0) {
        created = true;
        next = ::openat(fd, name.constData(),
                        O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
      }
    }
    ::close(fd);
    if (next < 0) return -1;
    struct stat st;
    if (::fstat(next, &st) != 0
        || (insideRoot && st.st_uid != static_cast<uid_t>(::getuid())
            && !(allowSystemRoot && st.st_uid == 0))) {
      ::close(next);
      return -1;
    }
    if (created && !chmodRoot.isEmpty()
        && (current == chmodRoot || current.startsWith(chmodRoot + QChar('/')))
        && ::fchmod(next, 0700) != 0) {
      ::close(next);
      return -1;
    }
    fd = next;
  }
  const QByteArray last = parts.last().toUtf8();
  if (last == "." || last == ".." || last.contains('\0')) { ::close(fd); return -1; }
  *leaf = QString::fromUtf8(last);
  return fd;
}

// Abre un archivo de las sondas una sola vez, recorriendo los padres con
// openat(O_NOFOLLOW) y comprobando el inode abierto. El fd se hereda al hijo
// para que éste no vuelva a resolver el nombre (sin ventana TOCTOU).
int openVerifiedRead(const QString &path, const QStringList &roots) {
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return -1;
  if (path.contains(QChar('\0')) || path.contains(QChar('\n')) || path.contains(QChar('\r')))
    return -1;
  const QString clean = QDir::cleanPath(path);
  QString root;
  for (const QString &candidate : roots) {
    const QString cr = QDir::cleanPath(candidate);
    if ((clean == cr || clean.startsWith(cr + QChar('/')))
        && ownedByUser(cr) && !hasSymLink(cr)) { root = cr; break; }
  }
  if (root.isEmpty()) return -1;
  QString leaf;
  const int parent = openVerifiedParent(path, &leaf, false, root, root);
  if (parent < 0) return -1;
  const int raw = ::openat(parent, leaf.toUtf8().constData(),
                           O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
  ::close(parent);
  if (raw < 0) return -1;
  struct stat st;
  if (::fstat(raw, &st) != 0 || !S_ISREG(st.st_mode) || st.st_nlink > 1
      || st.st_uid != static_cast<uid_t>(::getuid())) {
    ::close(raw);
    return -1;
  }
  // Por encima de los fds bajos que QProcess reserva para sus tuberías.
  const int fd = ::fcntl(raw, F_DUPFD_CLOEXEC, 20);
  ::close(raw);
  return fd;
}

// Abre un recurso de imagen o icono bajo roots fijos, sin symlinks y con
// uid/nlink/tope verificados en el fd abierto. Root del sistema permite uid 0.
int openVerifiedAsset(const QString &path, const QStringList &roots) {
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return -1;
  if (path.contains(QChar('\0')) || path.contains(QChar('\n')) || path.contains(QChar('\r')))
    return -1;
  const QString clean = QDir::cleanPath(path);
  QString root;
  for (const QString &candidate : roots) {
    const QString cr = QDir::cleanPath(candidate);
    if (clean == cr || clean.startsWith(cr + QChar('/'))) { root = cr; break; }
  }
  if (root.isEmpty()) return -1;
  // uid 0 sólo en los cuatro directorios fijos de iconos del sistema.
  const bool systemRoot = root == QStringLiteral("/usr/local/share/icons")
                          || root == QStringLiteral("/usr/share/icons")
                          || root == QStringLiteral("/usr/share/pixmaps")
                          || root == QStringLiteral("/usr/local/share/pixmaps");
  QString leaf;
  const int parent = openVerifiedParent(path, &leaf, false, root, root,
                                        QString(), systemRoot);
  if (parent < 0) return -1;
  const int fd = ::openat(parent, leaf.toUtf8().constData(),
                          O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
  ::close(parent);
  if (fd < 0) return -1;
  struct stat st;
  const uid_t uid = static_cast<uid_t>(::getuid());
  if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_nlink > 1
      || st.st_size > 8 * 1024 * 1024
      || (st.st_uid != uid && !(systemRoot && st.st_uid == 0))) {
    ::close(fd);
    return -1;
  }
  return fd;
}

bool assetExists(const QString &path, const QStringList &roots) {
  const int fd = openVerifiedAsset(path, roots);
  if (fd < 0) return false;
  ::close(fd);
  return true;
}

struct VerifiedFd {
  int fd = -1;
  bool asStdin = false;
  ~VerifiedFd() { if (fd >= 0) ::close(fd); }
};

// Envuelve xdg-open en bwrap con --clearenv: el fd verificado se monta en la
// ruta original y un tmpfs vacío aísla los XDG para no usar mimeapps.list.
// Sólo se pasa el socket de Wayland, nunca D-Bus (evita portales fuera del
// namespace). Sin --die-with-parent: al ser --unshare-pid, matar a bwrap
// cierra su namespace.
QStringList openWrapArgs(const QString &path, int fd,
                         const QStringList &command = QStringList()) {
  QStringList wrap = {
    QStringLiteral("--unshare-net"), QStringLiteral("--unshare-pid"),
    QStringLiteral("--clearenv"),
    QStringLiteral("--setenv"), QStringLiteral("HOME"), QStringLiteral("/luma-mime"),
    QStringLiteral("--setenv"), QStringLiteral("PATH"), QStringLiteral("/usr/bin:/bin"),
    QStringLiteral("--setenv"), QStringLiteral("XDG_CONFIG_HOME"), QStringLiteral("/luma-mime"),
    QStringLiteral("--setenv"), QStringLiteral("XDG_DATA_HOME"), QStringLiteral("/luma-mime"),
    QStringLiteral("--setenv"), QStringLiteral("XDG_CONFIG_DIRS"), QStringLiteral("/etc/xdg"),
    QStringLiteral("--setenv"), QStringLiteral("XDG_DATA_DIRS"), QStringLiteral("/usr/share")
  };
  const QByteArray lang = qgetenv("LANG");
  if (!lang.isEmpty())
    wrap << QStringLiteral("--setenv") << QStringLiteral("LANG") << QString::fromLocal8Bit(lang);
  const QByteArray lcAll = qgetenv("LC_ALL");
  if (!lcAll.isEmpty())
    wrap << QStringLiteral("--setenv") << QStringLiteral("LC_ALL") << QString::fromLocal8Bit(lcAll);
  const QByteArray desktop = qgetenv("XDG_CURRENT_DESKTOP");
  if (!desktop.isEmpty())
    wrap << QStringLiteral("--setenv") << QStringLiteral("XDG_CURRENT_DESKTOP")
         << QString::fromLocal8Bit(desktop);
  for (const QString &ro : {QStringLiteral("/usr"), QStringLiteral("/bin"),
                            QStringLiteral("/lib"), QStringLiteral("/lib64"),
                            QStringLiteral("/etc")}) {
    wrap << QStringLiteral("--ro-bind") << ro << ro;
  }
  wrap << QStringLiteral("--proc") << QStringLiteral("/proc")
       << QStringLiteral("--dev") << QStringLiteral("/dev");
  // Sólo nodos de render para EGL: nunca card* (modesetting del compositor).
  const QFileInfoList renders = QDir(QStringLiteral("/dev/dri"))
    .entryInfoList({QStringLiteral("renderD*")}, QDir::System | QDir::NoSymLinks);
  for (const QFileInfo &render : renders) {
    if (render.ownerId() != 0) continue;
    wrap << QStringLiteral("--dev-bind") << render.filePath() << render.filePath();
  }
  const QString runtime = QString::fromLocal8Bit(qgetenv("XDG_RUNTIME_DIR"));
  const QString wayland = QString::fromLocal8Bit(qgetenv("WAYLAND_DISPLAY"));
  const QString socket = runtime + QChar('/') + wayland;
  struct stat sockSt;
  const bool socketOk = ::lstat(socket.toUtf8().constData(), &sockSt) == 0
                        && S_ISSOCK(sockSt.st_mode)
                        && sockSt.st_uid == static_cast<uid_t>(::getuid());
  if (runtime.startsWith(QChar('/')) && ownedByUser(runtime)
      && !wayland.isEmpty() && !wayland.contains(QChar('/')) && socketOk) {
    wrap << QStringLiteral("--setenv") << QStringLiteral("XDG_RUNTIME_DIR") << runtime
         << QStringLiteral("--setenv") << QStringLiteral("WAYLAND_DISPLAY") << wayland
         << QStringLiteral("--dir") << runtime
         << QStringLiteral("--ro-bind") << socket << socket;
  }
  QString current;
  const QStringList parts = path.split(QChar('/'), Qt::SkipEmptyParts);
  for (int i = 0; i < parts.size() - 1; ++i) {
    current += QChar('/') + parts[i];
    wrap << QStringLiteral("--dir") << current;
  }
  wrap << QStringLiteral("--tmpfs") << QStringLiteral("/luma-mime")
       << QStringLiteral("--ro-bind-fd") << QString::number(fd) << path;
  if (command.isEmpty()) wrap << QStringLiteral("xdg-open") << path;
  else wrap << command;
  return wrap;
}

// Lee un JSON acotado bajo un directorio fijo, sin seguir symlinks y validando
// uid y nlink en la hoja. Devuelve bytes vacíos si algo falla.
QByteArray readBoundedJson(const QString &path, const QString &trustedDir,
                           int maxBytes, bool allowSystemRoot = false) {
  QString leaf;
  const QString dirClean = QDir::cleanPath(trustedDir);
  const int parent = openVerifiedParent(path, &leaf, false, dirClean, dirClean,
                                        QString(), allowSystemRoot);
  if (parent < 0) return QByteArray();
  const int fd = ::openat(parent, leaf.toUtf8().constData(),
                          O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
  ::close(parent);
  if (fd < 0) return QByteArray();
  struct stat st;
  const uid_t uid = static_cast<uid_t>(::getuid());
  if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_nlink > 1
      || st.st_size > maxBytes
      || (st.st_uid != uid && !(allowSystemRoot && st.st_uid == 0))) {
    ::close(fd);
    return QByteArray();
  }
  QFile file;
  if (!file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle)) {
    ::close(fd);
    return QByteArray();
  }
  return file.read(maxBytes);
}

struct DesktopEntry {
  QString id;
  QString name;
  QString icon;
  QString exec;
  bool terminal = false;
};

QStringList appDirs(const QString &home, const QString &dataHome) {
  const QString userDir = dataHome.startsWith(QChar('/'))
    ? dataHome + QStringLiteral("/applications")
    : home + QStringLiteral("/.local/share/applications");
  return {userDir, QStringLiteral("/usr/local/share/applications"),
          QStringLiteral("/usr/share/applications")};
}

DesktopEntry readDesktopEntry(const QString &dir, const QString &fileName,
                              bool systemDir) {
  DesktopEntry entry;
  const QString path = dir + QChar('/') + fileName;
  QString leaf;
  const int parent = openVerifiedParent(path, &leaf, false, dir, dir,
                                        QString(), systemDir);
  if (parent < 0) return entry;
  const int fd = ::openat(parent, leaf.toUtf8().constData(),
                          O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
  ::close(parent);
  if (fd < 0) return entry;
  struct stat st;
  const uid_t uid = static_cast<uid_t>(::getuid());
  if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_nlink > 1
      || st.st_size > 65536
      || (st.st_uid != uid && !(systemDir && st.st_uid == 0))) {
    ::close(fd);
    return entry;
  }
  QFile file;
  if (!file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle)) {
    ::close(fd);
    return entry;
  }
  const QString text = QString::fromUtf8(file.read(65536));
  bool inEntry = false;
  QString type;
  QString noDisplay;
  QString hidden;
  const QStringList lines = text.split(QChar('\n'));
  for (const QString &raw : lines) {
    const QString line = raw.trimmed();
    if (line.isEmpty() || line.startsWith(QChar('#'))) continue;
    if (line.startsWith(QChar('['))) {
      inEntry = line == QStringLiteral("[Desktop Entry]");
      continue;
    }
    if (!inEntry) continue;
    const int eq = line.indexOf(QChar('='));
    if (eq <= 0) continue;
    const QString key = line.left(eq).trimmed();
    const QString value = line.mid(eq + 1).trimmed();
    if (key == QStringLiteral("Name")) entry.name = value;
    else if (key == QStringLiteral("Exec")) entry.exec = value;
    else if (key == QStringLiteral("Icon")) entry.icon = value;
    else if (key == QStringLiteral("Type")) type = value;
    else if (key == QStringLiteral("Terminal")) entry.terminal =
      value.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0;
    else if (key == QStringLiteral("NoDisplay")) noDisplay = value;
    else if (key == QStringLiteral("Hidden")) hidden = value;
  }
  if (entry.name.isEmpty() || (type.size() > 0 && type != QStringLiteral("Application"))
      || entry.terminal
      || noDisplay.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0
      || hidden.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0)
    return DesktopEntry();
  entry.id = fileName;
  return entry;
}

QVariantMap parseDesktopFile(const QString &dir, const QString &fileName,
                             bool systemDir) {
  const DesktopEntry entry = readDesktopEntry(dir, fileName, systemDir);
  if (entry.id.isEmpty()) return QVariantMap();
  return QVariantMap{
    {QStringLiteral("id"), entry.id},
    {QStringLiteral("name"), entry.name},
    {QStringLiteral("icon"), entry.icon}
  };
}

// Tokeniza Exec según Desktop Entry Spec: comillas, escapes, %% y códigos %f...
// Devuelve lista vacía si hay controles, comillas sin cerrar o % inválido.
QStringList parseExec(const QString &exec) {
  QStringList out;
  QString token;
  bool quoted = false;
  QChar quote;
  bool inToken = false;
  for (int i = 0; i < exec.size(); ++i) {
    const QChar ch = exec[i];
    const ushort code = ch.unicode();
    if (code < 0x20 || code == 0x7f) return QStringList();
    if (quoted) {
      if (ch == quote) { quoted = false; continue; }
      if (quote == QChar('"') && ch == QChar('\\') && i + 1 < exec.size()) {
        const QChar next = exec[++i];
        if (next != QChar('"') && next != QChar('\\')
            && next != QChar('`') && next != QChar('$')) return QStringList();
        token += next;
        continue;
      }
      token += ch;
      continue;
    }
    if (ch == QChar('\'') || ch == QChar('"')) {
      quoted = true;
      quote = ch;
      inToken = true;
      continue;
    }
    if (ch == QChar('\\')) {
      if (i + 1 >= exec.size()) return QStringList();
      const QChar next = exec[++i];
      if (next.unicode() < 0x20 || next.unicode() == 0x7f) return QStringList();
      token += next;
      inToken = true;
      continue;
    }
    if (ch == QChar('%')) {
      if (i + 1 >= exec.size()) return QStringList();
      const QChar next = exec[++i];
      if (next == QChar('%')) { token += QChar('%'); inToken = true; continue; }
      if (QStringLiteral("fFuUdDnNickvm").contains(next)) continue;
      return QStringList();
    }
    if (ch.isSpace()) {
      if (inToken) { out << token; token.clear(); inToken = false; }
      continue;
    }
    token += ch;
    inToken = true;
    if (out.size() > 32 || token.size() > 4096) return QStringList();
  }
  if (quoted || out.size() > 32) return QStringList();
  if (inToken) out << token;
  return out;
}

// Prefijos: rechaza también intérpretes versionados (python3.14, lua5.4, gawk).
const QStringList BLOCKED_PREFIXES = {
  QStringLiteral("sh"), QStringLiteral("bash"), QStringLiteral("dash"),
  QStringLiteral("zsh"), QStringLiteral("fish"), QStringLiteral("ksh"),
  QStringLiteral("csh"), QStringLiteral("tcsh"), QStringLiteral("env"),
  QStringLiteral("node"), QStringLiteral("bun"), QStringLiteral("deno"),
  QStringLiteral("python"), QStringLiteral("perl"), QStringLiteral("ruby"),
  QStringLiteral("php"), QStringLiteral("lua"), QStringLiteral("awk"),
  QStringLiteral("gawk"), QStringLiteral("sed"), QStringLiteral("busybox"),
  QStringLiteral("xargs"), QStringLiteral("bwrap"), QStringLiteral("unshare"),
  QStringLiteral("sudo"), QStringLiteral("pkexec"), QStringLiteral("su"),
  QStringLiteral("doas"), QStringLiteral("flatpak"), QStringLiteral("snap"),
  QStringLiteral("systemd-run"), QStringLiteral("nohup"), QStringLiteral("setsid"),
  QStringLiteral("timeout"), QStringLiteral("qml")
};

bool isBlockedProgram(const QString &canonical) {
  const QString base = QFileInfo(canonical).fileName().toLower();
  for (const QString &prefix : BLOCKED_PREFIXES) {
    if (base.startsWith(prefix)) return true;
  }
  const int fd = ::open(canonical.toUtf8().constData(),
                        O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
  if (fd < 0) return true;
  char head[2] = {0, 0};
  const ssize_t n = ::read(fd, head, sizeof(head));
  ::close(fd);
  return n == 2 && head[0] == '#' && head[1] == '!';
}

// Sistema: /usr/bin y /usr/local/bin, root y sin escritura de grupo/otros.
// Usuario: $HOME/.local/bin, del usuario y sin symlinks ni escritura ajena.
QString resolveProgram(const QString &name, const QString &home) {
  if (name.isEmpty() || name.size() > 256 || name.contains(QChar('\0'))
      || name.contains(QChar('\n')) || name.contains(QChar('\r'))) return QString();
  const QStringList candidates = name.contains(QChar('/'))
    ? QStringList{name}
    : QStringList{home + QStringLiteral("/.local/bin/") + name,
                  QStringLiteral("/usr/local/bin/") + name,
                  QStringLiteral("/usr/bin/") + name,
                  QStringLiteral("/bin/") + name};
  const uid_t uid = static_cast<uid_t>(::getuid());
  for (const QString &candidate : candidates) {
    if (!candidate.startsWith(QChar('/'))) continue;
    const bool userCandidate = candidate.startsWith(home + QStringLiteral("/.local/bin/"));
    const QStringList parts = candidate.split(QChar('/'), Qt::SkipEmptyParts);
    bool badPath = false;
    QString current;
    for (const QString &part : parts) {
      if (part == QStringLiteral(".") || part == QStringLiteral("..")) { badPath = true; break; }
      current += QChar('/') + part;
      struct stat st;
      if (::lstat(current.toUtf8().constData(), &st) != 0
          || (st.st_mode & (0022 | S_ISUID | S_ISGID)) != 0
          || (S_ISLNK(st.st_mode) && (userCandidate || st.st_uid != 0))) {
        badPath = true;
        break;
      }
    }
    if (badPath) continue;
    const QFileInfo info(candidate);
    const QString canon = info.canonicalFilePath();
    const bool isSystem = canon.startsWith(QStringLiteral("/usr/local/bin/"))
                          || canon.startsWith(QStringLiteral("/usr/bin/"))
                          || canon.startsWith(QStringLiteral("/bin/"))
                          || canon.startsWith(QStringLiteral("/usr/lib/"));
    const bool isUser = canon.startsWith(home + QStringLiteral("/.local/bin/"));
    const QFileInfo resolved(canon);
    struct stat targetSt;
    if (::stat(canon.toUtf8().constData(), &targetSt) != 0
        || (targetSt.st_mode & (S_ISUID | S_ISGID)) != 0
        || (!isSystem && !isUser) || !resolved.isFile()
        || resolved.ownerId() != (isSystem ? 0u : static_cast<uint>(uid))
        || (resolved.permissions() & (QFileDevice::WriteGroup | QFileDevice::WriteOther))
        || !(resolved.permissions() & QFileDevice::ExeUser)) continue;
    if (isBlockedProgram(canon)) continue;
    return canon;
  }
  return QString();
}

bool validArgs(const QString &prog, const QStringList &a, const QStringList &roots) {
  const auto number = [](const QString &text, int max) {
    return !text.isEmpty() && text.size() <= 8
           && QRegularExpression(QStringLiteral("^[0-9]+$")).match(text).hasMatch()
           && text.toInt() <= max;
  };
  if (prog == QStringLiteral("echo")) return a.size() <= 31;
  if (prog == QStringLiteral("sleep"))
    return a.size() == 1 && number(a[0], 30);
  if (prog == QStringLiteral("jq"))
    return a.size() == 3 && a[0] == QStringLiteral("-r")
           && a[1] == QStringLiteral("-n") && a[2].size() <= 512;
  if (prog == QStringLiteral("stat"))
    return a.size() == 4 && a[0] == QStringLiteral("-L")
           && a[1] == QStringLiteral("-c") && a[2] == QStringLiteral("%s")
           && previewPathOk(a[3], roots);
  if (prog == QStringLiteral("head"))
    return a.size() == 3 && a[0] == QStringLiteral("-c") && number(a[1], 65536)
           && previewPathOk(a[2], roots);
  if (prog == QStringLiteral("identify"))
    return a.size() == 4 && a[0] == QStringLiteral("-ping")
           && a[1] == QStringLiteral("-format") && a[2] == QStringLiteral("%wx%h")
           && previewPathOk(a[3], roots);
  if (prog == QStringLiteral("pdfinfo"))
    return a.size() == 1 && previewPathOk(a[0], roots);
  if (prog == QStringLiteral("ffprobe"))
    return a.size() == 9
           && a[0] == QStringLiteral("-v") && a[1] == QStringLiteral("error")
           && a[2] == QStringLiteral("-protocol_whitelist") && a[3] == QStringLiteral("pipe")
           && a[4] == QStringLiteral("-show_entries")
           && a[5] == QStringLiteral("stream=width,height:format=duration")
           && a[6] == QStringLiteral("-of")
           && a[7] == QStringLiteral("default=noprint_wrappers=1")
           && previewPathOk(a[8], roots);
  if (prog == QStringLiteral("fd")) {
    if (a.size() < 10 || a.size() > 40
        || a[0] != QStringLiteral("--color=never")
        || a[1] != QStringLiteral("--no-ignore")
        || a[2] != QStringLiteral("--type=f") || a[3] != QStringLiteral("--type=d")
        || a[4] != QStringLiteral("--max-results") || !number(a[5], 500)
        || a[6] != QStringLiteral("--fixed-strings")) return false;
    int i = 7;
    while (i + 1 < a.size() && a[i] == QStringLiteral("--exclude")) i += 2;
    if (i + 3 != a.size() || a[i] != QStringLiteral("--")) return false;
    const QString &pattern = a[i + 1];
    const QString &root = a[i + 2];
    if (pattern.contains(QChar('\0')) || pattern.size() > 256) return false;
    return previewPathOk(root, roots);
  }
  if (prog == QStringLiteral("curl")) {
    if (a.size() != 7 || a[0] != QStringLiteral("-q") || a[1] != QStringLiteral("-fsS")
        || a[2] != QStringLiteral("--max-time") || a[3] != QStringLiteral("6")
        || a[4] != QStringLiteral("--max-filesize") || a[5] != QStringLiteral("65536"))
      return false;
    const QString &raw = a[6];
    if (raw.size() > 256 || raw.contains(QChar('@')) || raw.contains(QStringLiteral("..")))
      return false;
    for (const QChar ch : raw) {
      if (ch.unicode() < 0x20 || ch.unicode() == 0x7f) return false;
    }
    if (raw.contains(QStringLiteral("%0d"), Qt::CaseInsensitive)
        || raw.contains(QStringLiteral("%0a"), Qt::CaseInsensitive)
        || raw.contains(QStringLiteral("%09"), Qt::CaseInsensitive)) return false;
    const QUrl url(raw);
    if (!url.isValid() || url.scheme() != QStringLiteral("https")
        || !url.userInfo().isEmpty() || !url.fragment().isEmpty()
        || (url.port() != -1 && url.port() != 443)) return false;
    if (url.host() == QStringLiteral("api.frankfurter.dev"))
      return url.path() == QStringLiteral("/v1/latest");
    if (url.host() == QStringLiteral("open.er-api.com"))
      return QRegularExpression(QStringLiteral("^/v6/latest/[A-Z]{3}$"))
        .match(url.path()).hasMatch();
    return false;
  }
  if (prog == QStringLiteral("xdg-open"))
    return a.size() == 1 && previewPathOk(a[0], roots)
           && SAFE_OPEN_EXTS.contains(QFileInfo(a[0]).suffix().toLower());
  if (prog == QStringLiteral("wl-copy")) {
    if (a.size() != 2 || a[0] != QStringLiteral("--") || a[1].size() > 4096) return false;
    for (const QChar ch : a[1]) {
      const ushort code = ch.unicode();
      if (code < 0x20 || code == 0x7f || (code >= 0x80 && code <= 0x9f)) return false;
    }
    return true;
  }
  return false;
}

}  // namespace

HostBridge::HostBridge(QObject *parent) : QObject(parent) {
  // Tope global de memoria de decodificación en el proceso anfitrión.
  QImageReader::setAllocationLimit(32);
}

bool HostBridge::checkArgs(const QString &prog, const QStringList &args,
                           const QStringList &roots) {
  return validArgs(prog, args, roots);
}

QString HostBridge::env(const QString &name) const {
  if (!ALLOWED_ENV.contains(name)) return QString();
  return QString::fromLocal8Bit(qgetenv(name.toUtf8().constData()));
}

QString HostBridge::configHome() const {
  const QString xdg = env(QStringLiteral("XDG_CONFIG_HOME"));
  if (xdg.startsWith(QChar('/'))) return xdg;
  return env(QStringLiteral("HOME")) + QStringLiteral("/.config");
}

QString HostBridge::cacheHome() const {
  const QString xdg = env(QStringLiteral("XDG_CACHE_HOME"));
  if (xdg.startsWith(QChar('/'))) return xdg;
  return env(QStringLiteral("HOME")) + QStringLiteral("/.cache");
}

QString HostBridge::stateHome() const {
  const QString xdg = env(QStringLiteral("XDG_STATE_HOME"));
  if (xdg.startsWith(QChar('/'))) return xdg;
  return env(QStringLiteral("HOME")) + QStringLiteral("/.local/state");
}

QString HostBridge::runtimeDir() const {
  const QString xdg = env(QStringLiteral("XDG_RUNTIME_DIR"));
  if (xdg.startsWith(QChar('/')) && ownedByUser(xdg)) return xdg;
  return QString();
}

QStringList HostBridge::allowedRoots() const {
  return {
    configHome() + QStringLiteral("/luma"),
    cacheHome() + QStringLiteral("/luma"),
    stateHome() + QStringLiteral("/luma")
  };
}

QStringList HostBridge::searchRoots() const {
  const QString home = env(QStringLiteral("HOME"));
  QStringList out;
  const QStringList dirs = {
    home + QStringLiteral("/Documents"), home + QStringLiteral("/Downloads"),
    home + QStringLiteral("/Pictures"), home + QStringLiteral("/Videos"),
    home + QStringLiteral("/Desktop")
  };
  for (const QString &dir : dirs) {
    const QFileInfo info(dir);
    if (info.isDir() && !hasSymLink(dir) && rootUsable(dir)) out << dir;
  }
  return out;
}

QVariantMap HostBridge::config() const {
  QVariantMap features;
  for (const QString &key : ALL_FEATURES) features.insert(key, false);
  for (const QString &key : DEFAULT_FEATURES) features.insert(key, true);

  QVariantMap out;
  out.insert(QStringLiteral("features"), features);
  out.insert(QStringLiteral("quicklinks"), QVariantMap());
  out.insert(QStringLiteral("animations"), true);
  out.insert(QStringLiteral("source"), QStringLiteral("defaults"));

  const QString path = configHome() + QStringLiteral("/luma/config.json");
  const auto read = readText(path, 65536);
  if (!read.value(QStringLiteral("ok")).toBool()) return out;

  const QJsonDocument doc = QJsonDocument::fromJson(read.value(QStringLiteral("text")).toString().toUtf8());
  if (!doc.isObject()) return out;
  const QJsonObject root = doc.object();

  bool applied = false;
  if (root.value(QStringLiteral("features")).isObject()) {
    const QJsonObject saved = root.value(QStringLiteral("features")).toObject();
    for (const QString &key : ALL_FEATURES) {
      if (!saved.contains(key) || !saved.value(key).isBool()) continue;
      features.insert(key, saved.value(key).toBool());
      applied = true;
    }
  }
  out.insert(QStringLiteral("features"), features);
  if (root.value(QStringLiteral("animations")).isBool()) {
    out.insert(QStringLiteral("animations"), root.value(QStringLiteral("animations")).toBool());
    applied = true;
  }
  if (applied) out.insert(QStringLiteral("source"), QStringLiteral("user"));

  QVariantMap links;
  const QJsonObject savedLinks = root.value(QStringLiteral("quicklinks")).toObject();
  for (const QString &key : savedLinks.keys()) {
    if (links.size() >= 64
        || !QRegularExpression(QStringLiteral("^@[A-Za-z0-9._-]+$")).match(key).hasMatch())
      continue;
    const QString url = savedLinks.value(key).toString();
    if (url.size() == 0 || url.size() > 512) continue;
    bool controls = false;
    for (const QChar ch : url) {
      const ushort code = ch.unicode();
      if (code < 0x20 || code == 0x7f || ch.isSpace()) { controls = true; break; }
    }
    if (controls) continue;
    const QUrl parsed(url);
    if (!parsed.isValid() || parsed.host().isEmpty()
        || (parsed.scheme() != QStringLiteral("https")
            && parsed.scheme() != QStringLiteral("http"))
        || !parsed.userInfo().isEmpty()) continue;
    links.insert(key, url);
  }
  out.insert(QStringLiteral("quicklinks"), links);
  return out;
}

// Ningún componente bajo `root` puede ser un symlink; los directorios que
// contienen al propio tema (HOME o checkout enlazado) sí pueden serlo.
bool hasSymLinkUnder(const QString &path, const QString &root) {
  const QString base = QDir::cleanPath(root);
  const QString clean = QDir::cleanPath(path);
  if (!clean.startsWith(base + QChar('/')) || QFileInfo(base).isSymLink()) return true;
  QString current = clean;
  while (current.size() > base.size()) {
    if (QFileInfo(current).isSymLink()) return true;
    const int slash = current.lastIndexOf(QChar('/'));
    if (slash <= base.size()) break;
    current = current.left(slash);
  }
  return false;
}

QString themeRootFor(const QString &id, const QString &configDir) {
  const QString userRoot = QDir::cleanPath(configDir + QStringLiteral("/luma/themes/") + id);
  const QFileInfo userSpec(userRoot + QStringLiteral("/theme.jsonc"));
  if (userSpec.isFile() && !QFileInfo(userRoot).isSymLink() && ownedByUser(userRoot))
    return userRoot;
  const QString catalogRoot = QDir::cleanPath(
    QFileInfo(QStringLiteral(LUMA_QML_MAIN)).absolutePath()
    + QStringLiteral("/../../themes/") + id);
  const QFileInfo dir(catalogRoot);
  if (dir.isDir() && !dir.isSymLink()
      && (dir.ownerId() == 0 || ownedByUser(catalogRoot)))
    return catalogRoot;
  return QString();
}

QVariantMap HostBridge::theme() const {
  const QString binDir = QCoreApplication::applicationDirPath();
  const QStringList candidates = {
    QStringLiteral(LUMA_THEMES_INDEX),
    QDir::cleanPath(binDir + QStringLiteral("/../share/luma/themes/index.json")),
    QDir::cleanPath(binDir + QStringLiteral("/../themes/index.json"))
  };
  QJsonArray themes;
  for (const QString &index : candidates) {
    const QString dir = QFileInfo(index).absolutePath();
    const bool systemIndex = QFileInfo(dir).ownerId() == 0;
    const QByteArray bytes = readBoundedJson(index, dir, 1024 * 1024, systemIndex);
    const QJsonDocument doc = QJsonDocument::fromJson(bytes);
    if (doc.isObject() && doc.object().value(QStringLiteral("themes")).isArray()) {
      themes = doc.object().value(QStringLiteral("themes")).toArray();
      break;
    }
  }
  if (themes.isEmpty()) return QVariantMap();

  const QRegularExpression validId(QStringLiteral("^[a-z0-9][a-z0-9._-]*\\z"));
  const QString configDir = QDir::cleanPath(configHome() + QStringLiteral("/luma"));
  const QString omarchyDir = QDir::cleanPath(configHome() + QStringLiteral("/omarchy"));
  QString requested;
  const QByteArray userCfg = readBoundedJson(
    configDir + QStringLiteral("/config.json"), configDir, 65536);
  const QJsonDocument cfgDoc = QJsonDocument::fromJson(userCfg);
  if (cfgDoc.isObject()) {
    const QString candidate = cfgDoc.object().value(QStringLiteral("theme")).toString();
    if (validId.match(candidate).hasMatch()) requested = candidate;
  }
  if (requested.isEmpty()) {
    const QByteArray shellCfg = readBoundedJson(
      omarchyDir + QStringLiteral("/shell.json"), omarchyDir, 1024 * 1024);
    const QJsonDocument shellDoc = QJsonDocument::fromJson(shellCfg);
    if (shellDoc.isObject()) {
      const QJsonArray plugins = shellDoc.object().value(QStringLiteral("plugins")).toArray();
      for (const QJsonValue &item : plugins) {
        if (!item.isObject()) continue;
        const QJsonObject obj = item.toObject();
        if (obj.value(QStringLiteral("id")).toString() != QStringLiteral("angel-jasg.luma"))
          continue;
        const QString candidate = obj.value(QStringLiteral("theme")).toString();
        if (validId.match(candidate).hasMatch()) requested = candidate;
      }
    }
  }
  if (requested.isEmpty()) requested = QStringLiteral("glass");

  QVariantMap catalog;
  QVariantMap found;
  for (const QJsonValue &item : themes) {
    if (!item.isObject()) continue;
    const QJsonObject entry = item.toObject();
    const QString id = entry.value(QStringLiteral("id")).toString();
    const QVariantMap resolved = entry.value(QStringLiteral("theme")).toVariant().toMap();
    if (!id.isEmpty()) catalog.insert(id, resolved);
    if (id == requested) found = resolved;
  }
  if (found.isEmpty() && themes.first().isObject()) {
    // No suplantar un preset o built-in con el primer tema del catálogo.
    found = themes.first().toObject().value(QStringLiteral("theme")).toVariant().toMap();
  }
  found.insert(QStringLiteral("id"), requested);

  QVariantMap custom;
  if (cfgDoc.isObject()) {
    const QJsonObject presets = cfgDoc.object().value(QStringLiteral("themes")).toObject();
    for (const QString &key : presets.keys()) {
      if (validId.match(key).hasMatch() && presets.value(key).isObject())
        custom.insert(key, presets.value(key).toVariant().toMap());
    }
  }
  const QString userDir = QDir::cleanPath(configDir + QStringLiteral("/themes/") + requested);
  const QByteArray spec = readBoundedJson(userDir + QStringLiteral("/theme.jsonc"),
                                          userDir, 65536);
  found.insert(QStringLiteral("requested"), requested);
  found.insert(QStringLiteral("catalog"), catalog);
  found.insert(QStringLiteral("custom"), custom);
  found.insert(QStringLiteral("spec"), QString::fromUtf8(spec));
  return found;
}

// Resuelve `background.image` contra el tema activo real (spec de usuario,
// catálogo o preset) y devuelve una URL local ya validada: raster <= 8 MiB,
// sin `..`, sin symlinks bajo la raíz del tema ni propietario ajeno.
QString HostBridge::resolveThemeBackground(const QString &id,
                                           const QString &image) const {
  static const QRegularExpression validId(QStringLiteral("^[a-z0-9][a-z0-9._-]*\\z"));
  if (!validId.match(id).hasMatch()) return QString();
  if (image.isEmpty() || !image.startsWith(QStringLiteral("assets/"))
      || image.contains(QStringLiteral("..")) || image.contains(QChar('\\'))
      || image.size() > 256) return QString();
  const QString ext = QFileInfo(image).suffix().toLower();
  if (ext != QStringLiteral("png") && ext != QStringLiteral("jpg")
      && ext != QStringLiteral("jpeg") && ext != QStringLiteral("webp")
      && ext != QStringLiteral("avif") && ext != QStringLiteral("gif"))
    return QString();
  const QString root = themeRootFor(id, configHome());
  if (root.isEmpty()) return QString();
  const QString path = QDir::cleanPath(root + QChar('/') + image);
  if (!path.startsWith(root + QChar('/'))) return QString();
  const QFileInfo info(path);
  if (hasSymLinkUnder(path, root) || !info.isFile() || info.isSymLink()
      || info.size() > 8 * 1024 * 1024) return QString();
  if (info.ownerId() != 0 && info.ownerId() != static_cast<uint>(::getuid()))
    return QString();
  return QUrl::fromLocalFile(path).toString();
}

QVariantList HostBridge::desktopApps() const {
  const QStringList dirs = appDirs(env(QStringLiteral("HOME")),
                                   env(QStringLiteral("XDG_DATA_HOME")));
  const QString userDir = dirs.first();

  QVariantList out;
  QSet<QString> seen;
  for (const QString &dir : dirs) {
    if (out.size() >= 400) break;
    const bool systemDir = dir != userDir;
    const QFileInfo info(dir);
    if (!info.isDir() || hasSymLink(dir)) continue;
    if (systemDir && info.ownerId() != 0) continue;
    const QFileInfoList files = QDir(dir).entryInfoList({QStringLiteral("*.desktop")},
      QDir::Files | QDir::NoSymLinks, QDir::Name);
    for (const QFileInfo &file : files) {
      if (out.size() >= 400) break;
      const QString id = file.fileName();
      if (seen.contains(id)) continue;
      const QVariantMap parsed = parseDesktopFile(dir, id, systemDir);
      if (parsed.isEmpty()) continue;
      seen.insert(id);
      out << parsed;
    }
  }
  return out;
}

QStringList HostBridge::assetRoots() const {
  const QString home = env(QStringLiteral("HOME"));
  return previewRoots() << home + QStringLiteral("/.local/share/icons")
                        << QStringLiteral("/usr/local/share/icons")
                        << QStringLiteral("/usr/share/icons")
                        << QStringLiteral("/usr/share/pixmaps");
}

QImage HostBridge::loadImage(const QString &path, int maxDim) const {
  const int fd = openVerifiedAsset(path, assetRoots());
  if (fd < 0) return QImage();
  QFile file;
  if (!file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle)) {
    ::close(fd);
    return QImage();
  }
  QImageReader reader(&file);
  const QByteArray format = reader.format().toUpper();
  const bool systemIcon = path.startsWith(QStringLiteral("/usr/share/icons/"))
                          || path.startsWith(QStringLiteral("/usr/local/share/icons/"));
  const bool allowed = format == "PNG" || format == "JPEG" || format == "GIF"
                       || format == "WEBP" || (systemIcon && format == "SVG");
  if (!allowed) return QImage();
  reader.setFormat(format);
  const QSize hint = reader.size();
  if (!hint.isValid() || hint.width() <= 0 || hint.height() <= 0
      || hint.width() > 8192 || hint.height() > 8192) return QImage();
  const int limit = qMax(16, qMin(1024, maxDim));
  const double scale = qMin(1.0, double(limit) / qMax(hint.width(), hint.height()));
  const QSize target(qMax(1, qRound(hint.width() * scale)),
                     qMax(1, qRound(hint.height() * scale)));
  reader.setScaledSize(target);
  return reader.read();
}

QString HostBridge::appIconPath(const QString &id) const {
  if (id.isEmpty() || id.size() > 256
      || !QRegularExpression(QStringLiteral("^[A-Za-z0-9._+-]+\\.desktop$"))
           .match(id).hasMatch()) return QString();
  const QString home = env(QStringLiteral("HOME"));
  const QStringList dirs = appDirs(home, env(QStringLiteral("XDG_DATA_HOME")));
  const QString userDir = dirs.first();
  QString icon;
  for (const QString &dir : dirs) {
    const bool systemDir = dir != userDir;
    const QFileInfo info(dir);
    if (!info.isDir() || hasSymLink(dir)) continue;
    if (systemDir && info.ownerId() != 0) continue;
    const DesktopEntry entry = readDesktopEntry(dir, id, systemDir);
    if (entry.id.isEmpty()) continue;
    icon = entry.icon;
    break;
  }
  if (icon.isEmpty() || icon.size() > 256 || icon.contains(QChar('\0'))
      || icon.contains(QChar('\n')) || icon.contains(QChar('\r'))) return QString();
  if (m_iconCache.contains(icon)) return m_iconCache.value(icon);
  const QStringList roots = assetRoots();
  if (icon.startsWith(QChar('/'))) {
    return assetExists(icon, roots) ? icon : QString();
  }

  QStringList themes = {QStringLiteral("hicolor"), QStringLiteral("Adwaita"),
                        QStringLiteral("breeze")};
  const QByteArray desktop = qgetenv("XDG_CURRENT_DESKTOP");
  const QString current = QString::fromLocal8Bit(desktop).split(QChar(':')).first().trimmed().toLower();
  if (QRegularExpression(QStringLiteral("^[a-z0-9_-]+$")).match(current).hasMatch()
      && !themes.contains(current)) themes.prepend(current);

  const QStringList iconDirs = {
    home + QStringLiteral("/.local/share/icons"),
    QStringLiteral("/usr/local/share/icons"),
    QStringLiteral("/usr/share/icons"),
    QStringLiteral("/usr/share/pixmaps")
  };
  const QStringList sizes = {QStringLiteral("48x48"), QStringLiteral("64x64"),
                             QStringLiteral("scalable")};
  const QStringList exts = {QStringLiteral(".svg"), QStringLiteral(".png")};
  QString found;
  for (const QString &base : iconDirs) {
    if (base.endsWith(QStringLiteral("/pixmaps"))) {
      for (const QString &ext : exts) {
        const QString candidate = base + QChar('/') + icon + ext;
        if (assetExists(candidate, roots)) { found = candidate; break; }
      }
    } else {
      for (const QString &theme : themes) {
        for (const QString &size : sizes) {
          for (const QString &ext : exts) {
            const QString candidate = base + QChar('/') + theme + QChar('/')
              + size + QChar('/') + QStringLiteral("apps") + QChar('/') + icon + ext;
            if (assetExists(candidate, roots)) { found = candidate; break; }
          }
          if (!found.isEmpty()) break;
        }
        if (!found.isEmpty()) break;
      }
    }
    if (!found.isEmpty()) break;
  }
  if (m_iconCache.size() < 512) m_iconCache.insert(icon, found);
  return found;
}

QString HostBridge::localTime(const QString &zone) const {
  const QTimeZone tz(zone.toUtf8());
  if (!tz.isValid()) return QString();
  return QDateTime::currentDateTimeUtc().toTimeZone(tz).toString(QStringLiteral("HH:mm"));
}

bool HostBridge::launchApp(const QString &id) const {
  if (id.isEmpty() || id.size() > 256 || !id.endsWith(QStringLiteral(".desktop"))
      || !QRegularExpression(QStringLiteral("^[A-Za-z0-9._+-]+\\.desktop$"))
           .match(id).hasMatch()) return false;
  const QString home = env(QStringLiteral("HOME"));
  const QStringList dirs = appDirs(home, env(QStringLiteral("XDG_DATA_HOME")));
  const QString userDir = dirs.first();
  for (const QString &dir : dirs) {
    const bool systemDir = dir != userDir;
    const QFileInfo info(dir);
    if (!info.isDir() || hasSymLink(dir)) continue;
    if (systemDir && info.ownerId() != 0) continue;
    const DesktopEntry entry = readDesktopEntry(dir, id, systemDir);
    if (entry.id.isEmpty() || entry.exec.isEmpty() || entry.terminal) continue;
    const QStringList argv = parseExec(entry.exec);
    if (argv.isEmpty() || argv.size() > 32) continue;
    const QString program = resolveProgram(argv.first(), home);
    if (program.isEmpty()) continue;
    const QString xdgData = env(QStringLiteral("XDG_DATA_HOME"));
    QProcessEnvironment procEnv;
    procEnv.insert(QStringLiteral("HOME"), home);
    procEnv.insert(QStringLiteral("PATH"), QStringLiteral("/usr/local/bin:/usr/bin:/bin"));
    procEnv.insert(QStringLiteral("XDG_CONFIG_HOME"), configHome());
    procEnv.insert(QStringLiteral("XDG_DATA_HOME"),
                   xdgData.startsWith(QChar('/')) ? xdgData : home + QStringLiteral("/.local/share"));
    procEnv.insert(QStringLiteral("XDG_STATE_HOME"), stateHome());
    procEnv.insert(QStringLiteral("XDG_CONFIG_DIRS"), QStringLiteral("/etc/xdg"));
    procEnv.insert(QStringLiteral("XDG_DATA_DIRS"), QStringLiteral("/usr/local/share:/usr/share"));
    for (const QString &key : {QStringLiteral("LANG"), QStringLiteral("LC_ALL"),
                               QStringLiteral("XDG_RUNTIME_DIR"), QStringLiteral("WAYLAND_DISPLAY"),
                               QStringLiteral("DBUS_SESSION_BUS_ADDRESS"),
                               QStringLiteral("XDG_CURRENT_DESKTOP")}) {
      const QByteArray value = qgetenv(key.toUtf8().constData());
      if (!value.isEmpty()) procEnv.insert(key, QString::fromLocal8Bit(value));
    }
    QProcess proc;
    proc.setProgram(program);
    proc.setArguments(argv.mid(1));
    proc.setProcessEnvironment(procEnv);
    proc.setWorkingDirectory(home);
    return proc.startDetached();
  }
  return false;
}

QStringList HostBridge::previewRoots() const {
  const QString home = env(QStringLiteral("HOME"));
  return {
    home + QStringLiteral("/Documents"),
    home + QStringLiteral("/Downloads"),
    home + QStringLiteral("/Pictures"),
    home + QStringLiteral("/Videos"),
    home + QStringLiteral("/Desktop"),
    allowedRoots()[0], allowedRoots()[1], allowedRoots()[2]
  };
}

bool HostBridge::pathAllowed(const QString &path, QString *canonical) const {
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return false;
  if (path.contains(QChar('\0')) || path.contains(QChar('\n')) || path.contains(QChar('\r')))
    return false;
  if (hasSymLink(path)) return false;
  const QFileInfo info(path);
  const QString resolved = info.canonicalFilePath();
  const QString target = resolved.isEmpty() ? QDir::cleanPath(path) : resolved;
  const QStringList roots = allowedRoots();
  for (const QString &root : roots) {
    const QString cleanRoot = QDir::cleanPath(root);
    if (!rootUsable(cleanRoot)) continue;
    if (target.startsWith(cleanRoot + QChar('/'))) {
      if (canonical) *canonical = target;
      return true;
    }
  }
  return false;
}

bool HostBridge::readPathAllowed(const QString &path, QString *canonical) const {
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return false;
  if (path.contains(QChar('\0')) || path.contains(QChar('\n')) || path.contains(QChar('\r')))
    return false;
  if (hasSymLink(path)) return false;
  const QFileInfo info(path);
  const QString resolved = info.canonicalFilePath();
  const QString target = resolved.isEmpty() ? QDir::cleanPath(path) : resolved;
  for (const QString &root : previewRoots()) {
    const QString cleanRoot = QDir::cleanPath(root);
    if (!rootUsable(cleanRoot)) continue;
    if (target.startsWith(cleanRoot + QChar('/'))) {
      if (canonical) *canonical = target;
      return true;
    }
  }
  return false;
}

bool HostBridge::openPath(const QString &path) const {
  if (!checkArgs(QStringLiteral("xdg-open"), {path}, previewRoots())) return false;
  if (::access("/usr/bin/bwrap", X_OK) != 0) return false;
  const int fd = openVerifiedRead(path, previewRoots());
  if (fd < 0) return false;
  const int flags = ::fcntl(fd, F_GETFD);
  const bool ok = flags >= 0
                  && ::fcntl(fd, F_SETFD, flags & ~FD_CLOEXEC) == 0
                  && QProcess::startDetached(QStringLiteral("/usr/bin/bwrap"),
                                             openWrapArgs(path, fd),
                                             env(QStringLiteral("HOME")));
  ::close(fd);
  return ok;
}

QVariantMap HostBridge::run(const QStringList &argv, int timeoutMs, int maxBytes) const {
  if (argv.isEmpty() || argv.size() > 40) return fail(QStringLiteral("argv inválido"));
  for (const QString &item : argv) {
    if (item.isEmpty() || item.size() > 4096) return fail(QStringLiteral("argv inválido"));
  }
  if (argv.first().contains(QChar('/')) || !ALLOWED_PROGRAMS.contains(argv.first()))
    return fail(QStringLiteral("programa no permitido"));
  const QString home = env(QStringLiteral("HOME"));
  const QString prog = argv.first();
  QStringList args = argv.mid(1);
  if (!checkArgs(prog, args, previewRoots()))
    return fail(QStringLiteral("argumentos no permitidos"));
  if (timeoutMs < 1 || timeoutMs > 6000) return fail(QStringLiteral("timeout inválido"));
  if (maxBytes < 1 || maxBytes > 65536) return fail(QStringLiteral("tope inválido"));
  const bool needsSession = prog == QStringLiteral("wl-copy");
  const bool heavy = prog == QStringLiteral("ffprobe");

  int pathIndex = -1;
  if (prog == QStringLiteral("stat")) pathIndex = 3;
  else if (prog == QStringLiteral("head")) pathIndex = 2;
  else if (prog == QStringLiteral("identify")) pathIndex = 3;
  else if (prog == QStringLiteral("pdfinfo")) pathIndex = 0;
  else if (prog == QStringLiteral("ffprobe")) pathIndex = 8;

  VerifiedFd verified;
  if (pathIndex >= 0 && pathIndex < args.size()) {
    verified.fd = openVerifiedRead(args[pathIndex], previewRoots());
    if (verified.fd < 0) return fail(QStringLiteral("archivo no permitido"));
    if (prog == QStringLiteral("stat")) {
      // `stat` no lee stdin; usa el fd ya verificado sin reabrir por nombre.
      args[pathIndex] = QStringLiteral("/proc/self/fd/%1").arg(verified.fd);
    } else {
      // El resto lee stdin: el fd N conserva CLOEXEC y no pasa a delegados.
      verified.asStdin = true;
      if (prog == QStringLiteral("ffprobe")) {
        args[3] = QStringLiteral("pipe");
        args[8] = QStringLiteral("pipe:0");
      } else {
        args[pathIndex] = QStringLiteral("-");
      }
    }
  }

  QProcess proc;
  proc.setProgram(prog);
  proc.setArguments(args);
  proc.setProcessEnvironment(cleanEnvironment(home, needsSession));
  proc.setWorkingDirectory(home);
#if QT_VERSION >= QT_VERSION_CHECK(6, 7, 0)
  proc.setUnixProcessParameters(QProcess::UnixProcessFlag::CreateNewSession);
#else
  return fail(QStringLiteral("Qt sin grupos de procesos"));
#endif
#if defined(Q_OS_UNIX)
  const int inherited = verified.fd;
  const bool asStdin = verified.asStdin;
  proc.setChildProcessModifier([inherited, asStdin, heavy]() {
    const quint64 memBytes = (heavy ? 512ULL : 128ULL) * 1024 * 1024;
    const rlimit mem{memBytes, memBytes};
    const rlimit cpu{6, 7};
    const rlimit fsize{65536, 65536};
    ::setrlimit(RLIMIT_AS, &mem);
    ::setrlimit(RLIMIT_CPU, &cpu);
    ::setrlimit(RLIMIT_FSIZE, &fsize);
    if (inherited >= 0) {
      const int target = asStdin ? STDIN_FILENO : inherited;
      if (target != inherited && ::dup2(inherited, target) < 0) return;
      const int flags = ::fcntl(target, F_GETFD);
      if (flags >= 0) ::fcntl(target, F_SETFD, flags & ~FD_CLOEXEC);
    }
  });
#endif
  proc.start();
  if (!proc.waitForStarted(1000)) return fail(QStringLiteral("no se pudo iniciar"));

  QByteArray out;
  QByteArray err;
  QElapsedTimer timer;
  timer.start();
  while (proc.state() != QProcess::NotRunning) {
    if (timer.elapsed() > timeoutMs) {
      killGroup(proc);
      return fail(QStringLiteral("timeout"));
    }
    if (proc.waitForReadyRead(50)) {
      out += proc.readAllStandardOutput();
      err += proc.readAllStandardError();
      if (out.size() + err.size() > maxBytes) {
        killGroup(proc);
        return fail(QStringLiteral("salida demasiado grande"));
      }
    }
  }
  out += proc.readAllStandardOutput();
  err += proc.readAllStandardError();
  if (out.size() + err.size() > maxBytes) return fail(QStringLiteral("salida demasiado grande"));
  return QVariantMap{
    {QStringLiteral("ok"), proc.exitStatus() == QProcess::NormalExit},
    {QStringLiteral("exitCode"), proc.exitCode()},
    {QStringLiteral("stdout"), QString::fromUtf8(out)},
    {QStringLiteral("stderr"), QString::fromUtf8(err)}
  };
}

QVariantMap HostBridge::readText(const QString &path, int maxBytes) const {
  QString safe;
  if (!readPathAllowed(path, &safe)) return fail(QStringLiteral("ruta no permitida"));
  if (maxBytes < 1 || maxBytes > 65536) return fail(QStringLiteral("tope inválido"));
  QString root;
  for (const QString &candidate : previewRoots()) {
    const QString clean = QDir::cleanPath(candidate);
    if (safe.startsWith(clean + QChar('/'))) { root = clean; break; }
  }
  if (root.isEmpty()) return fail(QStringLiteral("ruta no permitida"));
  QString leaf;
  const int parent = openVerifiedParent(safe, &leaf, false, root, root);
  if (parent < 0) return fail(QStringLiteral("ruta no permitida"));
  const int fd = ::openat(parent, leaf.toUtf8().constData(),
                          O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
  ::close(parent);
  if (fd < 0) return fail(QStringLiteral("no se pudo abrir"));
  struct stat st;
  if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)
      || st.st_nlink > 1 || st.st_uid != static_cast<uid_t>(::getuid())) {
    ::close(fd);
    return fail(QStringLiteral("archivo no permitido"));
  }
  QFile file;
  if (!file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle)) {
    ::close(fd);
    return fail(QStringLiteral("no se pudo leer"));
  }
  const QByteArray data = file.read(maxBytes + 1);
  if (data.size() > maxBytes) return fail(QStringLiteral("archivo demasiado grande"));
  return QVariantMap{{QStringLiteral("ok"), true},
                     {QStringLiteral("text"), QString::fromUtf8(data)}};
}

QVariantMap HostBridge::writeText(const QString &path, const QString &text) const {
  QString safe;
  if (!pathAllowed(path, &safe)) return fail(QStringLiteral("ruta no permitida"));
  const QByteArray bytes = text.toUtf8();
  if (bytes.size() > 65536) return fail(QStringLiteral("texto demasiado grande"));

  QString root;
  for (const QString &candidate : allowedRoots()) {
    const QString clean = QDir::cleanPath(candidate);
    if (safe.startsWith(clean + QChar('/'))) { root = clean; break; }
  }
  if (root.isEmpty()) return fail(QStringLiteral("ruta no permitida"));

  QString leaf;
  const QString createFrom = existingOwnedAncestor(root);
  if (createFrom.isEmpty()) return fail(QStringLiteral("ruta no permitida"));
  const int dirfd = openVerifiedParent(safe, &leaf, true, root, createFrom, root);
  if (dirfd < 0) return fail(QStringLiteral("directorio no creado"));
  // Endurece también el directorio si ya existía con el umask del sistema.
  if (::fchmod(dirfd, 0700) != 0) {
    ::close(dirfd);
    return fail(QStringLiteral("directorio no asegurado"));
  }
  const QByteArray target = leaf.toUtf8();
  struct stat st;
  if (::fstatat(dirfd, target.constData(), &st, AT_SYMLINK_NOFOLLOW) == 0
      && (!S_ISREG(st.st_mode) || st.st_uid != static_cast<uid_t>(::getuid()))) {
    ::close(dirfd);
    return fail(QStringLiteral("destino inválido"));
  }

  int tmpfd = -1;
  QByteArray tmpName;
  for (int attempt = 0; attempt < 16; ++attempt) {
    tmpName = QByteArray(".luma-write-") + QByteArray::number(::getpid())
              + QByteArray("-") + QByteArray::number(attempt)
              + QByteArray("-") + QByteArray::number(QDateTime::currentMSecsSinceEpoch() % 1000000);
    tmpfd = ::openat(dirfd, tmpName.constData(),
                     O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (tmpfd >= 0 || errno != EEXIST) break;
  }
  if (tmpfd < 0) { ::close(dirfd); return fail(QStringLiteral("no se pudo crear temporal")); }

  qint64 written = 0;
  while (written < bytes.size()) {
    const ssize_t n = ::write(tmpfd, bytes.constData() + written, bytes.size() - written);
    if (n <= 0) {
      ::close(tmpfd);
      ::unlinkat(dirfd, tmpName.constData(), 0);
      ::close(dirfd);
      return fail(QStringLiteral("escritura fallida"));
    }
    written += n;
  }
  if (::fsync(tmpfd) != 0) {
    ::close(tmpfd);
    ::unlinkat(dirfd, tmpName.constData(), 0);
    ::close(dirfd);
    return fail(QStringLiteral("escritura fallida"));
  }
  ::close(tmpfd);
  if (::renameat(dirfd, tmpName.constData(), dirfd, target.constData()) != 0) {
    ::unlinkat(dirfd, tmpName.constData(), 0);
    ::close(dirfd);
    return fail(QStringLiteral("no se pudo reemplazar el destino"));
  }
  ::close(dirfd);
  return QVariantMap{{QStringLiteral("ok"), true}};
}

int HostBridge::selfTest() {
  QTemporaryDir isolated;
  if (!isolated.isValid()) {
    std::cerr << "host-bridge: no se pudo crear directorio aislado\n";
    return 1;
  }
  const QByteArray oldHome = qgetenv("HOME");
  const QByteArray oldConfig = qgetenv("XDG_CONFIG_HOME");
  const QByteArray oldCache = qgetenv("XDG_CACHE_HOME");
  const QByteArray oldState = qgetenv("XDG_STATE_HOME");
  const QByteArray oldRuntime = qgetenv("XDG_RUNTIME_DIR");
  const QByteArray oldSentinel = qgetenv("LUMA_SENTINEL");
  const QByteArray oldWayland = qgetenv("WAYLAND_DISPLAY");
  const QByteArray oldDbus = qgetenv("DBUS_SESSION_BUS_ADDRESS");
  const QByteArray oldDesktop = qgetenv("XDG_CURRENT_DESKTOP");
  const QByteArray oldDataHome = qgetenv("XDG_DATA_HOME");
  qputenv("HOME", isolated.path().toUtf8());
  qputenv("XDG_CONFIG_HOME", isolated.path().toUtf8());
  qputenv("XDG_CACHE_HOME", isolated.path().toUtf8());
  qputenv("XDG_STATE_HOME", isolated.path().toUtf8());
  qputenv("XDG_RUNTIME_DIR", isolated.path().toUtf8());
  qputenv("LUMA_SENTINEL", QStringLiteral("no-debe-filtrarse").toUtf8());
  qputenv("WAYLAND_DISPLAY", QStringLiteral("luma-fake-wayland").toUtf8());
  qputenv("DBUS_SESSION_BUS_ADDRESS", QStringLiteral("unix:path=/tmp/luma-fake-bus").toUtf8());
  qputenv("XDG_CURRENT_DESKTOP", QStringLiteral("luma-fake").toUtf8());

  const HostBridge b;
  int passed = 0;
  int failed = 0;
  const auto check = [&](const char *name, bool ok) {
    if (ok) { ++passed; std::cout << "ok   " << name << "\n"; }
    else { ++failed; std::cout << "FAIL " << name << "\n"; }
  };

  check("env HOME", !b.env(QStringLiteral("HOME")).isEmpty());
  check("env no expone variables arbitrarias", b.env(QStringLiteral("LUMA_SENTINEL")).isEmpty());
  check("configHome aislado", b.configHome().startsWith(isolated.path()));
  check("cacheHome aislado", b.cacheHome().startsWith(isolated.path()));
  check("stateHome aislado", b.stateHome().startsWith(isolated.path()));
  check("runtimeDir absoluto", b.runtimeDir().startsWith(QChar('/')));

  const auto plain = b.run({QStringLiteral("echo"), QStringLiteral("hola")});
  check("run argv", plain.value(QStringLiteral("ok")).toBool()
                    && plain.value(QStringLiteral("stdout")).toString() == QStringLiteral("hola\n"));
  const auto meta = b.run({QStringLiteral("echo"), QStringLiteral("a; echo b")});
  check("run sin shell", meta.value(QStringLiteral("stdout")).toString()
                         == QStringLiteral("a; echo b\n"));
  check("run rechaza shell", !b.run({QStringLiteral("/bin/sh"), QStringLiteral("-c"),
                                     QStringLiteral("echo no")}).value(QStringLiteral("ok")).toBool());
  check("run rechaza ruta absoluta", !b.run({QStringLiteral("/bin/echo"),
                                             QStringLiteral("no")}).value(QStringLiteral("ok")).toBool());
  check("run rechaza argv vacío", !b.run({}).value(QStringLiteral("ok")).toBool());
  QStringList large;
  for (int i = 0; i < 33; ++i) large << QStringLiteral("x");
  check("run limita argv", !b.run(large).value(QStringLiteral("ok")).toBool());
  check("run limita timeout a 6 s", !b.run({QStringLiteral("echo"), QStringLiteral("x")}, 9000)
                                     .value(QStringLiteral("ok")).toBool());
  const auto envProbe = b.run({QStringLiteral("jq"), QStringLiteral("-r"), QStringLiteral("-n"),
    QStringLiteral("env.LUMA_SENTINEL // env.WAYLAND_DISPLAY // env.XDG_RUNTIME_DIR"
                   " // env.DBUS_SESSION_BUS_ADDRESS // env.XDG_CURRENT_DESKTOP"
                   " // \"limpio\"")});
  check("run limpia entorno", envProbe.value(QStringLiteral("ok")).toBool()
                              && envProbe.value(QStringLiteral("stdout")).toString().trimmed()
                                 == QStringLiteral("limpio"));
  const auto flood = b.run({QStringLiteral("jq"), QStringLiteral("-r"), QStringLiteral("-n"),
    QStringLiteral("\"a\" * 70000")});
  check("run topa salida a 64 KB", !flood.value(QStringLiteral("ok")).toBool()
                                   && flood.value(QStringLiteral("error")).toString()
                                      == QStringLiteral("salida demasiado grande"));
  const auto oom = b.run({QStringLiteral("jq"), QStringLiteral("-r"), QStringLiteral("-n"),
    QStringLiteral("[range(100000000)]")});
  check("run acota memoria del hijo", !oom.value(QStringLiteral("ok")).toBool());
  const QString home = b.env(QStringLiteral("HOME"));
  const QString docDir = home + QStringLiteral("/Documents");
  QDir().mkpath(docDir);
  check("searchRoots limitado a directorios del usuario",
        b.searchRoots().contains(docDir)
        && !b.searchRoots().contains(home)
        && !b.searchRoots().contains(home + QStringLiteral("/.ssh")));
  const QString sample = docDir + QStringLiteral("/probe.txt");
  {
    QFile probe(sample);
    if (probe.open(QIODevice::WriteOnly)) probe.write("hola");
  }
  const auto statOk = b.run({QStringLiteral("stat"), QStringLiteral("-L"),
                             QStringLiteral("-c"), QStringLiteral("%s"), sample});
  check("run permite stat en Documents", statOk.value(QStringLiteral("ok")).toBool()
                                         && statOk.value(QStringLiteral("stdout")).toString().trimmed()
                                            == QStringLiteral("4"));
  const auto headOk = b.run({QStringLiteral("head"), QStringLiteral("-c"),
                             QStringLiteral("65536"), sample});
  check("run permite head en Documents", headOk.value(QStringLiteral("ok")).toBool()
                                         && headOk.value(QStringLiteral("stdout")).toString()
                                            == QStringLiteral("hola"));
  const auto previewRead = b.readText(sample);
  check("readText permite Documents", previewRead.value(QStringLiteral("ok")).toBool()
                                      && previewRead.value(QStringLiteral("text")).toString()
                                         == QStringLiteral("hola"));
  check("run rechaza head sin tope", !b.run({QStringLiteral("head"), QStringLiteral("-c"),
                                             QStringLiteral("70000"), sample})
                                      .value(QStringLiteral("ok")).toBool());
  check("run rechaza stat fuera de roots",
        !b.run({QStringLiteral("stat"), QStringLiteral("-L"), QStringLiteral("-c"),
                QStringLiteral("%s"), home + QStringLiteral("/.ssh/id_rsa")})
          .value(QStringLiteral("ok")).toBool());
  const QString sampleLink = docDir + QStringLiteral("/link.txt");
  check("crea symlink de sonda", QFile::link(sample, sampleLink));
  check("run rechaza symlink en sonda",
        !b.run({QStringLiteral("head"), QStringLiteral("-c"), QStringLiteral("65536"),
                sampleLink}).value(QStringLiteral("ok")).toBool());
  check("validArgs acepta xdg-open en Documents",
        HostBridge::checkArgs(QStringLiteral("xdg-open"), {sample}, b.previewRoots()));
  check("validArgs rechaza xdg-open fuera de roots o symlink",
        !HostBridge::checkArgs(QStringLiteral("xdg-open"), {QStringLiteral("/etc/passwd")},
                               b.previewRoots())
        && !HostBridge::checkArgs(QStringLiteral("xdg-open"), {sampleLink}, b.previewRoots()));
  const QString desktop = docDir + QStringLiteral("/factura.desktop");
  check("validArgs rechaza xdg-open de tipos activos",
        !HostBridge::checkArgs(QStringLiteral("xdg-open"), {desktop}, b.previewRoots())
        && !HostBridge::checkArgs(QStringLiteral("xdg-open"),
          {docDir + QStringLiteral("/x.html")}, b.previewRoots())
        && !HostBridge::checkArgs(QStringLiteral("xdg-open"),
          {docDir + QStringLiteral("/run.sh")}, b.previewRoots()));
  check("validArgs acepta wl-copy tras -- y rechaza opciones y controles",
        HostBridge::checkArgs(QStringLiteral("wl-copy"),
          {QStringLiteral("--"), sample}, b.previewRoots())
        && !HostBridge::checkArgs(QStringLiteral("wl-copy"),
          {QStringLiteral("--clear")}, b.previewRoots())
        && !HostBridge::checkArgs(QStringLiteral("wl-copy"),
          {QStringLiteral("--"), QStringLiteral("a\nb")}, b.previewRoots())
        && !HostBridge::checkArgs(QStringLiteral("wl-copy"),
          {QStringLiteral("--"), QString(QChar(0x9b))}, b.previewRoots()));
  const QStringList fdValid = {
    QStringLiteral("fd"), QStringLiteral("--color=never"), QStringLiteral("--no-ignore"),
    QStringLiteral("--type=f"), QStringLiteral("--type=d"), QStringLiteral("--max-results"),
    QStringLiteral("100"), QStringLiteral("--fixed-strings"), QStringLiteral("--exclude"),
    QStringLiteral(".git"), QStringLiteral("--"), QStringLiteral("."), docDir
  };
  check("run permite fd acotado", b.run(fdValid).value(QStringLiteral("ok")).toBool());
  QStringList fdFull = {
    QStringLiteral("fd"), QStringLiteral("--color=never"), QStringLiteral("--no-ignore"),
    QStringLiteral("--type=f"), QStringLiteral("--type=d"), QStringLiteral("--max-results"),
    QStringLiteral("300"), QStringLiteral("--fixed-strings")
  };
  for (int i = 0; i < 13; ++i) {
    fdFull << QStringLiteral("--exclude") << QStringLiteral("dir") + QString::number(i);
  }
  fdFull << QStringLiteral("--") << QStringLiteral(".") << docDir;
  check("run acepta argv completo de Files.buildArgv",
        fdFull.size() == 37 && b.run(fdFull).value(QStringLiteral("ok")).toBool());
  QStringList fdHome = fdValid;
  fdHome.last() = home;
  check("run rechaza fd sobre HOME completo",
        !b.run(fdHome).value(QStringLiteral("ok")).toBool());
  QStringList fdExec = fdValid;
  fdExec.insert(7, QStringLiteral("-x"));
  fdExec.insert(8, QStringLiteral("sh"));
  check("run rechaza fd -x", !b.run(fdExec).value(QStringLiteral("ok")).toBool());
  const QStringList curlPrefix = {
    QStringLiteral("curl"), QStringLiteral("-q"), QStringLiteral("-fsS"),
    QStringLiteral("--max-time"), QStringLiteral("6"),
    QStringLiteral("--max-filesize"), QStringLiteral("65536")
  };
  QStringList curlOk = curlPrefix;
  curlOk << QStringLiteral("https://api.frankfurter.dev/v1/latest?base=MXN&symbols=USD");
  QStringList curlBadHost = curlPrefix;
  curlBadHost << QStringLiteral("https://example.com/x");
  QStringList curlOut = {QStringLiteral("curl"), QStringLiteral("-q"), QStringLiteral("-o"),
                         QStringLiteral("/tmp/x")};
  check("run rechaza curl a otro host", !b.run(curlBadHost).value(QStringLiteral("ok")).toBool());
  check("run rechaza curl -o", !b.run(curlOut).value(QStringLiteral("ok")).toBool());
  check("validArgs acepta curl del BCE",
        HostBridge::checkArgs(QStringLiteral("curl"), curlOk.mid(1), b.previewRoots()));
  QStringList curlCrlf = curlOk;
  curlCrlf.last() += QStringLiteral("%0d%0aA: x");
  check("validArgs rechaza CRLF en curl",
        !HostBridge::checkArgs(QStringLiteral("curl"), curlCrlf.mid(1), b.previewRoots()));
  const QStringList ffprobeArgs = {
    QStringLiteral("-v"), QStringLiteral("error"),
    QStringLiteral("-protocol_whitelist"), QStringLiteral("pipe"),
    QStringLiteral("-show_entries"), QStringLiteral("stream=width,height:format=duration"),
    QStringLiteral("-of"), QStringLiteral("default=noprint_wrappers=1"), sample
  };
  check("validArgs acepta sondas de preview",
        HostBridge::checkArgs(QStringLiteral("identify"),
          {QStringLiteral("-ping"), QStringLiteral("-format"), QStringLiteral("%wx%h"), sample},
          b.previewRoots())
        && HostBridge::checkArgs(QStringLiteral("pdfinfo"), {sample}, b.previewRoots())
        && HostBridge::checkArgs(QStringLiteral("ffprobe"), ffprobeArgs, b.previewRoots()));
  const int sampleFd = openVerifiedRead(sample, b.previewRoots());
  if (sampleFd >= 0) ::close(sampleFd);
  check("openVerifiedRead abre hoja verificada", sampleFd >= 20);
  check("openVerifiedRead rechaza symlink y fuera de roots",
        openVerifiedRead(sampleLink, b.previewRoots()) < 0
        && openVerifiedRead(QStringLiteral("/etc/passwd"), b.previewRoots()) < 0);
  const QStringList wrap = openWrapArgs(sample, 25);
  check("openWrapArgs monta fd verificado y aísla MIME",
        wrap.contains(QStringLiteral("--unshare-net"))
        && wrap.contains(QStringLiteral("--unshare-pid"))
        && wrap.contains(QStringLiteral("--clearenv"))
        && wrap.contains(QStringLiteral("--ro-bind-fd"))
        && wrap.contains(QStringLiteral("25"))
        && wrap.contains(QStringLiteral("--tmpfs"))
        && wrap.contains(QStringLiteral("/luma-mime"))
        && wrap.contains(QStringLiteral("XDG_DATA_DIRS"))
        && !wrap.contains(QStringLiteral("DBUS_SESSION_BUS_ADDRESS"))
        && wrap.contains(QStringLiteral("xdg-open")));
  check("run rechaza xdg-open directo y openPath rechaza symlink",
        !b.run({QStringLiteral("xdg-open"), sample}).value(QStringLiteral("ok")).toBool()
        && !b.openPath(sampleLink)
        && !b.openPath(QStringLiteral("/etc/passwd")));
  if (::access("/usr/bin/bwrap", X_OK) == 0) {
    const int bwrapFd = openVerifiedRead(sample, b.previewRoots());
    const int flags = ::fcntl(bwrapFd, F_GETFD);
    QByteArray inside;
    if (bwrapFd >= 0 && flags >= 0
        && ::fcntl(bwrapFd, F_SETFD, flags & ~FD_CLOEXEC) == 0) {
      QProcess sandbox;
      sandbox.setProcessEnvironment(cleanEnvironment(home, false));
      sandbox.start(QStringLiteral("/usr/bin/bwrap"),
        openWrapArgs(sample, bwrapFd, {QStringLiteral("head"), QStringLiteral("-c"),
                                       QStringLiteral("4"), sample}));
      if (sandbox.waitForFinished(3000)) inside = sandbox.readAllStandardOutput();
    }
    if (bwrapFd >= 0) ::close(bwrapFd);
    check("bwrap monta el fd verificado en la ruta original", inside == "hola");
  } else {
    std::cout << "omitido bwrap no instalado\n";
  }
  const QString png = docDir + QStringLiteral("/probe.png");
  {
    QFile image(png);
    if (image.open(QIODevice::WriteOnly)) {
      image.write(QByteArray::fromHex(
        "89504e470d0a1a0a0000000d4948445200000002000000030802000000368849d6"
        "0000000d49444154789c63f8cfc08086003ed405fb913349ec0000000049454e44ae426082"));
    }
  }
  QStringList videoArgs = QStringList{QStringLiteral("ffprobe")} + ffprobeArgs;
  videoArgs.last() = png;
  if (!QStandardPaths::findExecutable(QStringLiteral("identify")).isEmpty()) {
    const auto probeImg = b.run({QStringLiteral("identify"), QStringLiteral("-ping"),
      QStringLiteral("-format"), QStringLiteral("%wx%h"), png});
    check("run pasa fd verificado a identify", probeImg.value(QStringLiteral("ok")).toBool()
                                              && probeImg.value(QStringLiteral("stdout")).toString()
                                                 == QStringLiteral("2x3"));
  } else {
    std::cout << "omitido identify no instalado\n";
  }
  if (!QStandardPaths::findExecutable(QStringLiteral("ffprobe")).isEmpty()) {
    const auto probeVideo = b.run(videoArgs);
    check("run pasa fd por pipe a ffprobe", probeVideo.value(QStringLiteral("ok")).toBool()
                                            && probeVideo.value(QStringLiteral("stdout")).toString()
                                               .contains(QStringLiteral("width=2")));
  } else {
    std::cout << "omitido ffprobe no instalado\n";
  }
  check("validArgs rechaza jq con archivo extra",
        !HostBridge::checkArgs(QStringLiteral("jq"),
          {QStringLiteral("-r"), QStringLiteral("-n"), QStringLiteral("."), sample},
          b.previewRoots()));
  check("allowlist sin intérpretes",
        !ALLOWED_PROGRAMS.contains(QStringLiteral("node"))
        && !ALLOWED_PROGRAMS.contains(QStringLiteral("bwrap"))
        && !ALLOWED_PROGRAMS.contains(QStringLiteral("sh"))
        && !ALLOWED_PROGRAMS.contains(QStringLiteral("timeout")));
  check("allowlist de entorno acotada",
        ALLOWED_ENV.size() == 8 && !ALLOWED_ENV.contains(QStringLiteral("DBUS_SESSION_BUS_ADDRESS"))
        && !ALLOWED_ENV.contains(QStringLiteral("WAYLAND_DISPLAY")));
  bool hasSvg = false;
  for (const QByteArray &format : QImageReader::supportedImageFormats()) {
    if (format.compare("svg", Qt::CaseInsensitive) == 0) { hasSvg = true; break; }
  }
  check("Qt incluye plugin SVG para los iconos", hasSvg);
  const auto hang = b.run({QStringLiteral("sleep"), QStringLiteral("20")}, 800);
  check("run mata al superar timeout", !hang.value(QStringLiteral("ok")).toBool()
                                       && hang.value(QStringLiteral("error")).toString()
                                          == QStringLiteral("timeout"));
  check("localTime resuelve zonas y rechaza inválidas",
        QRegularExpression(QStringLiteral("^[0-9]{2}:[0-9]{2}$"))
          .match(b.localTime(QStringLiteral("Asia/Tokyo"))).hasMatch()
        && b.localTime(QStringLiteral("Marte/Ciudad")).isEmpty());

  const QString dir = b.configHome() + QStringLiteral("/luma");
  const QString file = dir + QStringLiteral("/self-test.txt");
  const QString outside = isolated.path() + QStringLiteral("/fuera.txt");
  const QString runtimeFile = b.runtimeDir() + QStringLiteral("/luma-menu-abc12/selection");
  check("writeText permitido", b.writeText(file, QStringLiteral("contenido"))
                               .value(QStringLiteral("ok")).toBool());
  const auto read = b.readText(file);
  check("readText permitido", read.value(QStringLiteral("ok")).toBool()
                              && read.value(QStringLiteral("text")).toString() == QStringLiteral("contenido"));
  const auto perms = QFileInfo(file).permissions();
  const auto ownerBits = QFileDevice::ReadUser | QFileDevice::WriteUser;
  const auto otherBits = QFileDevice::ReadGroup | QFileDevice::WriteGroup | QFileDevice::ExeGroup
                       | QFileDevice::ReadOther | QFileDevice::WriteOther | QFileDevice::ExeOther;
  check("writeText modo 0600", (perms & ownerBits) == ownerBits && !(perms & otherBits));
  const auto dirPerms = QFileInfo(dir).permissions();
  const auto dirOwner = QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner;
  const auto dirOther = QFileDevice::ReadGroup | QFileDevice::WriteGroup | QFileDevice::ExeGroup
                      | QFileDevice::ReadOther | QFileDevice::WriteOther | QFileDevice::ExeOther;
  check("directorio luma modo 0700", (dirPerms & dirOwner) == dirOwner && !(dirPerms & dirOther));
  const QString cacheDir = b.cacheHome() + QStringLiteral("/luma");
  QDir().mkpath(cacheDir);
  ::chmod(cacheDir.toUtf8().constData(), 0755);
  check("writeText endurece directorio existente a 0700",
        b.writeText(cacheDir + QStringLiteral("/rates-test.json"), QStringLiteral("{}"))
          .value(QStringLiteral("ok")).toBool()
        && (QFileInfo(cacheDir).permissions() & dirOther) == 0);
  const QString nested = dir + QStringLiteral("/a/b/f.txt");
  check("writeText en subdirectorios", b.writeText(nested, QStringLiteral("x"))
                                       .value(QStringLiteral("ok")).toBool());
  const auto dirA = QFileInfo(dir + QStringLiteral("/a")).permissions();
  const auto dirB = QFileInfo(dir + QStringLiteral("/a/b")).permissions();
  check("subdirectorios modo 0700", (dirA & dirOwner) == dirOwner && !(dirA & dirOther)
                                    && (dirB & dirOwner) == dirOwner && !(dirB & dirOther));
  check("readText rechaza fuera de roots", !b.readText(outside).value(QStringLiteral("ok")).toBool());
  check("writeText rechaza fuera de roots", !b.writeText(outside, QStringLiteral("x"))
                                             .value(QStringLiteral("ok")).toBool());
  check("readText rechaza root de runtime", !b.readText(runtimeFile)
                                             .value(QStringLiteral("ok")).toBool());

  const QString bigFile = dir + QStringLiteral("/big.txt");
  check("writeText rechaza más de 64 KB",
        !b.writeText(bigFile, QString(70000, QChar('a'))).value(QStringLiteral("ok")).toBool());
  check("writeText permitido a 64 KB",
        b.writeText(bigFile, QString(65536, QChar('a'))).value(QStringLiteral("ok")).toBool());
  check("readText topa el límite pedido",
        !b.readText(bigFile, 100).value(QStringLiteral("ok")).toBool());

  const QString link = dir + QStringLiteral("/link.txt");
  const QString linkDir = dir + QStringLiteral("/linkdir");
  check("crea symlink de prueba", QFile::link(file, link));
  check("crea symlink de directorio", QFile::link(dir, linkDir));
  check("readText rechaza symlink", !b.readText(link).value(QStringLiteral("ok")).toBool());
  check("writeText rechaza symlink", !b.writeText(link, QStringLiteral("x"))
                                     .value(QStringLiteral("ok")).toBool());
  check("readText rechaza symlink en padre",
        !b.readText(linkDir + QStringLiteral("/self-test.txt")).value(QStringLiteral("ok")).toBool());
  check("writeText rechaza symlink en padre",
        !b.writeText(linkDir + QStringLiteral("/nuevo.txt"), QStringLiteral("x"))
          .value(QStringLiteral("ok")).toBool());
  QString leaf;
  const int safeParent = openVerifiedParent(sample, &leaf, false, docDir, docDir);
  if (safeParent >= 0) ::close(safeParent);
  check("openVerifiedParent abre ruta limpia",
        safeParent >= 0 && leaf == QStringLiteral("probe.txt"));
  const int linkParent = openVerifiedParent(linkDir + QStringLiteral("/nuevo.txt"),
                                            &leaf, false, dir, dir);
  if (linkParent >= 0) ::close(linkParent);
  check("openVerifiedParent rechaza symlink en padre", linkParent < 0);
  const QString hardlink = docDir + QStringLiteral("/hard.txt");
  check("crea hardlink de prueba", ::link(sample.toUtf8().constData(),
                                         hardlink.toUtf8().constData()) == 0);
  check("readText rechaza hardlink", !b.readText(hardlink).value(QStringLiteral("ok")).toBool());

  const auto defaults = b.config();
  const QVariantMap defaultFeatures = defaults.value(QStringLiteral("features")).toMap();
  int defaultOn = 0;
  for (const QString &key : ALL_FEATURES) {
    if (defaultFeatures.value(key).toBool()) ++defaultOn;
  }
  check("config por defecto activa 3 features",
        defaultFeatures.size() == 15 && defaultOn == 3
        && defaultFeatures.value(QStringLiteral("files")).toBool()
        && defaultFeatures.value(QStringLiteral("previews")).toBool()
        && defaultFeatures.value(QStringLiteral("calc")).toBool()
        && defaults.value(QStringLiteral("source")).toString() == QStringLiteral("defaults"));

  const QString configPath = dir + QStringLiteral("/config.json");
  check("writeText de config de usuario",
        b.writeText(configPath,
          QStringLiteral("{\"features\":{\"calc\":false,\"web\":true,\"unknown\":true}}"))
         .value(QStringLiteral("ok")).toBool());
  const auto userCfg = b.config();
  const QVariantMap userFeatures = userCfg.value(QStringLiteral("features")).toMap();
  check("config de usuario mergea y descarta claves desconocidas",
        userFeatures.value(QStringLiteral("files")).toBool()
        && !userFeatures.value(QStringLiteral("calc")).toBool()
        && userFeatures.value(QStringLiteral("web")).toBool()
        && !userFeatures.contains(QStringLiteral("unknown"))
        && userFeatures.size() == 15
        && userCfg.value(QStringLiteral("source")).toString() == QStringLiteral("user"));
  check("config sin claves conocidas sigue en defaults",
        b.writeText(configPath, QStringLiteral("{\"features\":{\"unknown\":true}}"))
          .value(QStringLiteral("ok")).toBool()
        && b.config().value(QStringLiteral("source")).toString() == QStringLiteral("defaults"));
  check("writeText rechaza NUL en la ruta",
        !b.writeText(dir + QStringLiteral("/a\0b.txt"), QStringLiteral("x"))
          .value(QStringLiteral("ok")).toBool());
  check("config inválido cae a defaults",
        b.writeText(configPath, QStringLiteral("{ roto")).value(QStringLiteral("ok")).toBool()
        && b.config().value(QStringLiteral("source")).toString() == QStringLiteral("defaults"));
  const auto defaultTheme = b.theme();
  check("theme carga tokens del catalogo curado",
        !defaultTheme.isEmpty()
        && defaultTheme.value(QStringLiteral("palette")).toMap()
          .value(QStringLiteral("ink")).toString().length() > 0
        && defaultTheme.value(QStringLiteral("parts")).toMap()
          .value(QStringLiteral("panel")).toMap()
          .value(QStringLiteral("background")).toString().length() > 0);
  check("theme respeta el tema del config de usuario",
        b.writeText(configPath, QStringLiteral("{\"theme\":\"pixel-art\"}"))
          .value(QStringLiteral("ok")).toBool()
        && b.theme().value(QStringLiteral("id")).toString() == QStringLiteral("pixel-art")
        && b.theme().value(QStringLiteral("palette")).toMap()
          .value(QStringLiteral("accent")).toString() == QStringLiteral("#4de2ff")
        && b.theme().value(QStringLiteral("catalog")).toMap().contains(QStringLiteral("pixel-art"))
        && b.theme().value(QStringLiteral("requested")).toString() == QStringLiteral("pixel-art"));
  const QString userThemeDir = dir + QStringLiteral("/themes/mi-tema");
  check("theme expone JSONC de usuario y presets",
        b.writeText(userThemeDir + QStringLiteral("/theme.jsonc"),
          QStringLiteral("{\"apiVersion\":1,\"id\":\"mi-tema\"}"))
          .value(QStringLiteral("ok")).toBool()
        && b.writeText(configPath,
          QStringLiteral("{\"theme\":\"mi-tema\",\"themes\":{\"mi-preset\":{\"base\":\"glass\"}}}"))
          .value(QStringLiteral("ok")).toBool()
        && b.theme().value(QStringLiteral("spec")).toString()
           .contains(QStringLiteral("mi-tema"))
        && b.theme().value(QStringLiteral("custom")).toMap()
           .contains(QStringLiteral("mi-preset")));
  check("resolveThemeBackground valida imagen del tema de usuario y rechaza escapes",
        b.writeText(dir + QStringLiteral("/themes/mi-tema/assets/bg.png"),
                    QStringLiteral("png")).value(QStringLiteral("ok")).toBool()
        && b.resolveThemeBackground(QStringLiteral("mi-tema"),
             QStringLiteral("assets/bg.png")).endsWith(QStringLiteral("/assets/bg.png"))
        && b.resolveThemeBackground(QStringLiteral("mi-tema"),
             QStringLiteral("assets/../theme.jsonc")).isEmpty()
        && b.resolveThemeBackground(QStringLiteral("mi-tema"),
             QStringLiteral("assets/bg.svg")).isEmpty()
        && b.resolveThemeBackground(QStringLiteral("../escape"),
             QStringLiteral("assets/bg.png")).isEmpty());
  check("theme no suplanta presets ni built-ins en el catalogo",
        b.writeText(configPath, QStringLiteral("{\"theme\":\"glass\"}"))
          .value(QStringLiteral("ok")).toBool()
        && !b.theme().value(QStringLiteral("catalog")).toMap()
           .contains(QStringLiteral("glass")));
  check("config expone quicklinks http(s) y descarta otros esquemas",
        b.writeText(configPath, QStringLiteral(
          "{\"quicklinks\":{\"@gh\":\"https://github.com\","
          "\"@bad\":\"javascript:alert(1)\",\"x\":\"https://example.com\"}}"))
          .value(QStringLiteral("ok")).toBool()
        && b.config().value(QStringLiteral("quicklinks")).toMap()
           .value(QStringLiteral("@gh")).toString() == QStringLiteral("https://github.com")
        && b.config().value(QStringLiteral("quicklinks")).toMap().size() == 1);
  check("config expone animations para reduceMotion",
        b.writeText(configPath, QStringLiteral("{\"animations\":false}"))
          .value(QStringLiteral("ok")).toBool()
        && b.config().value(QStringLiteral("animations")).toBool() == false
        && b.writeText(configPath, QStringLiteral("{\"animations\":\"no\"}"))
           .value(QStringLiteral("ok")).toBool()
        && b.config().value(QStringLiteral("animations")).toBool() == true);

  const QString dataHome = isolated.path() + QStringLiteral("/xdgdata");
  const QString appsDir = dataHome + QStringLiteral("/applications");
  QDir().mkpath(appsDir);
  {
    QFile probe(appsDir + QStringLiteral("/luma-probe.desktop"));
    if (probe.open(QIODevice::WriteOnly))
      probe.write("[Desktop Entry]\nType=Application\nName=Probe App\nExec=probe %u\nIcon=probe\n");
    QFile hidden(appsDir + QStringLiteral("/hidden.desktop"));
    if (hidden.open(QIODevice::WriteOnly))
      hidden.write("[Desktop Entry]\nType=Application\nName=Hidden App\nNoDisplay=true\nExec=hidden\n");
  }
  qputenv("XDG_DATA_HOME", dataHome.toUtf8());
  const QVariantList apps = b.desktopApps();
  bool foundProbe = false;
  bool foundHidden = false;
  for (const QVariant &entry : apps) {
    const QVariantMap map = entry.toMap();
    const QString id = map.value(QStringLiteral("id")).toString();
    if (id == QStringLiteral("hidden.desktop")) foundHidden = true;
    if (id == QStringLiteral("luma-probe.desktop")) {
      foundProbe = map.value(QStringLiteral("name")).toString() == QStringLiteral("Probe App")
                   && map.value(QStringLiteral("icon")).toString() == QStringLiteral("probe")
                   && !map.contains(QStringLiteral("exec"));
    }
  }
  check("desktopApps lee .desktop y omite NoDisplay", foundProbe && !foundHidden);
  if (QFileInfo(QStringLiteral("/usr/share/applications")).isDir()) {
    qunsetenv("XDG_DATA_HOME");
    check("desktopApps lee directorio del sistema", b.desktopApps().size() > 0);
    qputenv("XDG_DATA_HOME", dataHome.toUtf8());
    if (QFileInfo::exists(QStringLiteral("/usr/share/applications/org.gnome.Evince.desktop"))) {
      const QString icon = b.appIconPath(QStringLiteral("org.gnome.Evince.desktop"));
      check("appIconPath resuelve y carga un icono del sistema",
            !icon.isEmpty() && !b.loadImage(icon).isNull());
    }
  }
  check("loadImage rechaza rutas fuera de roots y appIconPath rechaza traversal",
        b.loadImage(QStringLiteral("/etc/passwd")).isNull()
        && b.loadImage(sample).isNull()
        && b.appIconPath(QStringLiteral("../x.desktop")).isEmpty());
  check("parseExec desescapa comillas y códigos de campo",
        parseExec(QStringLiteral("echo \"hola mundo\" %%f %u"))
          == QStringList{QStringLiteral("echo"), QStringLiteral("hola mundo"),
                         QStringLiteral("%f")}
        && parseExec(QStringLiteral("echo 'a b'")).size() == 2);
  check("parseExec rechaza comillas abiertas, controles y % inválido",
        parseExec(QStringLiteral("echo \"sin cerrar")).isEmpty()
        && parseExec(QStringLiteral("echo a\nb")).isEmpty()
        && parseExec(QStringLiteral("echo a\\\nb")).isEmpty()
        && parseExec(QStringLiteral("echo %z")).isEmpty());
  check("resolveProgram acepta binarios del sistema y rechaza intérpretes",
        !resolveProgram(QStringLiteral("echo"), home).isEmpty()
        && resolveProgram(QStringLiteral("sh"), home).isEmpty()
        && resolveProgram(QStringLiteral("python3.14"), home).isEmpty()
        && resolveProgram(QStringLiteral("gawk"), home).isEmpty()
        && resolveProgram(QStringLiteral("bashbug"), home).isEmpty()
        && resolveProgram(QStringLiteral("bash -c"), home).isEmpty()
        && resolveProgram(QStringLiteral("/tmp/evil"), home).isEmpty());
  {
    QFile okApp(appsDir + QStringLiteral("/luma-echo.desktop"));
    if (okApp.open(QIODevice::WriteOnly))
      okApp.write("[Desktop Entry]\nType=Application\nName=Echo\nExec=echo -n %f\n");
    QFile shellApp(appsDir + QStringLiteral("/luma-shell.desktop"));
    if (shellApp.open(QIODevice::WriteOnly))
      shellApp.write("[Desktop Entry]\nType=Application\nName=Shell\nExec=bash -c 'id'\n");
    QFile singleApp(appsDir + QStringLiteral("/luma-single.desktop"));
    if (singleApp.open(QIODevice::WriteOnly))
      singleApp.write("[Desktop Entry]\nType=Application\nName=Single\nExec=echo %f\n");
    QFile termApp(appsDir + QStringLiteral("/luma-term.desktop"));
    if (termApp.open(QIODevice::WriteOnly))
      termApp.write("[Desktop Entry]\nType=Application\nName=Term\nExec=echo -n\nTerminal=true\n");
  }
  check("launchApp lanza argv validado",
        b.launchApp(QStringLiteral("luma-echo.desktop"))
        && b.launchApp(QStringLiteral("luma-single.desktop")));
  check("launchApp rechaza shell, Terminal, NoDisplay y traversal",
        !b.launchApp(QStringLiteral("luma-shell.desktop"))
        && !b.launchApp(QStringLiteral("luma-term.desktop"))
        && !b.launchApp(QStringLiteral("hidden.desktop"))
        && !b.launchApp(QStringLiteral("../luma-echo.desktop"))
        && !b.launchApp(QStringLiteral("no-existe.desktop")));
  const QString sysDesktop = QStringLiteral("/usr/share/applications/org.gnome.Evince.desktop");
  if (QFileInfo::exists(sysDesktop)) {
    const DesktopEntry sys = readDesktopEntry(QStringLiteral("/usr/share/applications"),
                                              QStringLiteral("org.gnome.Evince.desktop"), true);
    const QStringList argv = parseExec(sys.exec);
    check("parsea y resuelve un .desktop real del sistema", !argv.isEmpty()
                                                            && !resolveProgram(argv.first(), home)
                                                               .isEmpty());
  }

  qputenv("XDG_CONFIG_HOME", (isolated.path() + QStringLiteral("/nuevo/.config")).toUtf8());
  check("writeText crea padres ausentes bajo HOME",
        b.writeText(b.configHome() + QStringLiteral("/luma/config.json"), QStringLiteral("{}"))
         .value(QStringLiteral("ok")).toBool());

  qputenv("HOME", oldHome);
  qputenv("XDG_CONFIG_HOME", oldConfig);
  qputenv("XDG_CACHE_HOME", oldCache);
  qputenv("XDG_STATE_HOME", oldState);
  qputenv("XDG_RUNTIME_DIR", oldRuntime);
  qputenv("LUMA_SENTINEL", oldSentinel);
  qputenv("WAYLAND_DISPLAY", oldWayland);
  qputenv("DBUS_SESSION_BUS_ADDRESS", oldDbus);
  qputenv("XDG_CURRENT_DESKTOP", oldDesktop);
  qputenv("XDG_DATA_HOME", oldDataHome);

  std::cout << "\nhost-bridge: " << passed << " passed, " << failed << " failed\n";
  return failed > 0 ? 1 : 0;
}
