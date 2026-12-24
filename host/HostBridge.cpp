#include "HostBridge.hpp"

#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QTemporaryFile>
#include <fcntl.h>
#include <signal.h>
#include <unistd.h>
#include <iostream>

namespace {

// Sólo tres sondas sin E/S de archivos. El resto entra con validación de
// argumentos por programa cuando se conecte la UI de F1.
const QStringList ALLOWED_PROGRAMS = {
  QStringLiteral("echo"), QStringLiteral("sleep"), QStringLiteral("jq")
};

const QStringList ALLOWED_ENV = {
  QStringLiteral("HOME"), QStringLiteral("XDG_CONFIG_HOME"),
  QStringLiteral("XDG_CACHE_HOME"), QStringLiteral("XDG_STATE_HOME"),
  QStringLiteral("XDG_RUNTIME_DIR"), QStringLiteral("LANG"), QStringLiteral("LC_ALL")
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
    QDir parent(current);
    if (!parent.cdUp()) return false;
    current = parent.absolutePath();
  }
  return ownedByUser(current) && !hasSymLink(current);
}

QProcessEnvironment cleanEnvironment() {
  QProcessEnvironment env;
  env.insert(QStringLiteral("HOME"), QDir::homePath());
  env.insert(QStringLiteral("PATH"), QStringLiteral("/usr/bin:/bin"));
  const QByteArray lang = qgetenv("LANG");
  if (!lang.isEmpty()) env.insert(QStringLiteral("LANG"), QString::fromLocal8Bit(lang));
  const QByteArray lcAll = qgetenv("LC_ALL");
  if (!lcAll.isEmpty()) env.insert(QStringLiteral("LC_ALL"), QString::fromLocal8Bit(lcAll));
  return env;
}

void killGroup(QProcess &proc) {
  const qint64 pid = proc.processId();
  if (pid > 0) ::kill(-static_cast<pid_t>(pid), SIGKILL);
  proc.kill();
  proc.waitForFinished(1000);
}

}  // namespace

HostBridge::HostBridge(QObject *parent) : QObject(parent) {}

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

bool HostBridge::pathAllowed(const QString &path, QString *canonical) const {
  if (path.isEmpty() || !path.startsWith(QChar('/'))) return false;
  if (hasSymLink(path)) return false;
  const QFileInfo info(path);
  const QString resolved = info.canonicalFilePath();
  const QString target = resolved.isEmpty() ? QDir::cleanPath(path) : resolved;
  for (const QString &root : allowedRoots()) {
    const QString cleanRoot = QDir::cleanPath(root);
    if (!rootUsable(cleanRoot)) continue;
    if (target.startsWith(cleanRoot + QChar('/'))) {
      if (canonical) *canonical = target;
      return true;
    }
  }
  return false;
}

QVariantMap HostBridge::run(const QStringList &argv, int timeoutMs, int maxBytes) const {
  if (argv.isEmpty() || argv.size() > 32) return fail(QStringLiteral("argv inválido"));
  for (const QString &item : argv) {
    if (item.isEmpty() || item.size() > 4096) return fail(QStringLiteral("argv inválido"));
  }
  if (argv.first().contains(QChar('/')) || !ALLOWED_PROGRAMS.contains(argv.first()))
    return fail(QStringLiteral("programa no permitido"));
  if (argv.first() == QStringLiteral("jq")
      && (argv.size() < 3 || argv.size() > 4
          || argv[1] != QStringLiteral("-r") || argv[2] != QStringLiteral("-n")))
    return fail(QStringLiteral("argumentos jq no permitidos"));
  if (argv.first() == QStringLiteral("sleep")
      && (argv.size() != 2
          || !QRegularExpression(QStringLiteral("^[0-9]+$")).match(argv[1]).hasMatch()
          || argv[1].toInt() > 30))
    return fail(QStringLiteral("argumentos sleep no permitidos"));
  if (timeoutMs < 1 || timeoutMs > 6000) return fail(QStringLiteral("timeout inválido"));
  if (maxBytes < 1 || maxBytes > 65536) return fail(QStringLiteral("tope inválido"));

  QProcess proc;
  proc.setProgram(argv.first());
  proc.setArguments(argv.mid(1));
  proc.setProcessEnvironment(cleanEnvironment());
  proc.setWorkingDirectory(QDir::homePath());
#if QT_VERSION >= QT_VERSION_CHECK(6, 7, 0)
  proc.setUnixProcessParameters(QProcess::UnixProcessFlag::CreateNewSession);
#else
  return fail(QStringLiteral("Qt sin grupos de procesos"));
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
  if (!pathAllowed(path, &safe)) return fail(QStringLiteral("ruta no permitida"));
  if (maxBytes < 1 || maxBytes > 65536) return fail(QStringLiteral("tope inválido"));
  const int fd = ::open(safe.toUtf8().constData(), O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
  if (fd < 0) return fail(QStringLiteral("no se pudo abrir"));
  QFile file;
  if (!file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle))
    return fail(QStringLiteral("no se pudo leer"));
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
  const QFileInfo info(safe);
  if (info.exists() && (info.isSymLink() || !info.isFile()))
    return fail(QStringLiteral("destino inválido"));
  if (!QDir().mkpath(info.absolutePath())) return fail(QStringLiteral("directorio no creado"));

  const auto dirOwner = QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner;
  const QString targetDir = QDir::cleanPath(info.absolutePath());
  for (const QString &root : allowedRoots()) {
    const QString cleanRoot = QDir::cleanPath(root);
    if (targetDir != cleanRoot && !targetDir.startsWith(cleanRoot + QChar('/'))) continue;
    if (!ownedByUser(cleanRoot)) return fail(QStringLiteral("root no propio"));
    QStringList chain;
    QString cur = targetDir;
    while (cur != cleanRoot && cur.startsWith(cleanRoot + QChar('/'))) {
      chain.prepend(cur);
      QDir up(cur);
      if (!up.cdUp()) return fail(QStringLiteral("ruta padre inválida"));
      cur = up.absolutePath();
    }
    chain.prepend(cleanRoot);
    for (const QString &dir : chain) {
      if (!QFile::setPermissions(dir, dirOwner))
        return fail(QStringLiteral("permisos de directorio"));
    }
    break;
  }

  QTemporaryFile tmp(info.absolutePath() + QStringLiteral("/.luma-write-XXXXXX"));
  tmp.setAutoRemove(true);
  if (!tmp.open()) return fail(QStringLiteral("no se pudo crear temporal"));
  if (tmp.write(bytes) != bytes.size() || !tmp.flush()) return fail(QStringLiteral("escritura fallida"));
  tmp.close();
  if (!tmp.rename(safe)) return fail(QStringLiteral("no se pudo reemplazar el destino"));
  tmp.setAutoRemove(false);
  return QVariantMap{{QStringLiteral("ok"), true}};
}

int HostBridge::selfTest() {
  QTemporaryDir isolated;
  if (!isolated.isValid()) {
    std::cerr << "host-bridge: no se pudo crear directorio aislado\n";
    return 1;
  }
  qputenv("XDG_CONFIG_HOME", isolated.path().toUtf8());
  qputenv("XDG_CACHE_HOME", isolated.path().toUtf8());
  qputenv("XDG_STATE_HOME", isolated.path().toUtf8());
  qputenv("XDG_RUNTIME_DIR", isolated.path().toUtf8());
  qputenv("LUMA_SENTINEL", QStringLiteral("no-debe-filtrarse").toUtf8());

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
    QStringLiteral("env.LUMA_SENTINEL // \"limpio\"")});
  check("run limpia entorno", envProbe.value(QStringLiteral("ok")).toBool()
                              && envProbe.value(QStringLiteral("stdout")).toString().trimmed()
                                 == QStringLiteral("limpio"));
  const auto flood = b.run({QStringLiteral("jq"), QStringLiteral("-r"), QStringLiteral("-n"),
    QStringLiteral("\"a\" * 70000")});
  check("run topa salida a 64 KB", !flood.value(QStringLiteral("ok")).toBool()
                                   && flood.value(QStringLiteral("error")).toString()
                                      == QStringLiteral("salida demasiado grande"));
  check("run rechaza fd", !b.run({QStringLiteral("fd"), QStringLiteral("."),
                                  QStringLiteral("/tmp")}).value(QStringLiteral("ok")).toBool());
  check("allowlist sin intérpretes ni red",
        !ALLOWED_PROGRAMS.contains(QStringLiteral("node"))
        && !ALLOWED_PROGRAMS.contains(QStringLiteral("curl"))
        && !ALLOWED_PROGRAMS.contains(QStringLiteral("bwrap"))
        && !ALLOWED_PROGRAMS.contains(QStringLiteral("fd")));
  check("allowlist de entorno acotada",
        ALLOWED_ENV.size() == 7 && !ALLOWED_ENV.contains(QStringLiteral("DBUS_SESSION_BUS_ADDRESS"))
        && !ALLOWED_ENV.contains(QStringLiteral("WAYLAND_DISPLAY")));
  const auto hang = b.run({QStringLiteral("sleep"), QStringLiteral("20")}, 800);
  check("run mata al superar timeout", !hang.value(QStringLiteral("ok")).toBool()
                                       && hang.value(QStringLiteral("error")).toString()
                                          == QStringLiteral("timeout"));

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

  std::cout << "\nhost-bridge: " << passed << " passed, " << failed << " failed\n";
  return failed > 0 ? 1 : 0;
}
