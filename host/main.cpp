// Anfitrión independiente de Luma para Linux Wayland.
// Carga QML propio sin Quickshell ni módulos de Omarchy y crea una superficie
// layer-shell con LayerShellQt. 0.1.4 sigue viviendo en el plugin.

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QFile>
#include <QGuiApplication>
#include <QQuickImageProvider>
#include <QQuickWindow>
#include <QScreen>
#include <QUrl>
#include <QTemporaryDir>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>
#include <QtDebug>
#include <cstdlib>
#include <iostream>

#include <LayerShellQt/Window>

#include "HostBridge.hpp"

extern char **environ;

namespace {

// El anfitrión no hereda variables de carga ni de rutas: QT_PLUGIN_PATH,
// LD_PRELOAD o XDG_DATA_DIRS podrían inyectar código o imports externos.
// La plataforma se fija abajo.
void scrubHostEnv() {
  const QStringList fixed = {
    QStringLiteral("LD_PRELOAD"), QStringLiteral("LD_LIBRARY_PATH"),
    QStringLiteral("LD_AUDIT"), QStringLiteral("XDG_DATA_DIRS"),
    QStringLiteral("XDG_CONFIG_DIRS")
  };
  QStringList names;
  for (char **entry = ::environ; entry && *entry; ++entry) {
    const QByteArray line(*entry);
    const int eq = line.indexOf('=');
    if (eq <= 0) continue;
    const QByteArray name = line.left(eq);
    const QString key = QString::fromLocal8Bit(name);
    if (key.startsWith(QStringLiteral("QT_")) || key.startsWith(QStringLiteral("QML"))
        || fixed.contains(key)) {
      names << key;
    }
  }
  for (const QString &name : names)
    ::unsetenv(name.toLocal8Bit().constData());
}

bool hasSymLinkInPath(const QString &path) {
  const QStringList parts = path.split(QChar('/'), Qt::SkipEmptyParts);
  QString current;
  if (path.startsWith(QChar('/'))) current = QStringLiteral("/");
  for (const QString &part : parts) {
    if (current == QStringLiteral("/")) current += part;
    else if (current.isEmpty()) current = part;
    else current += QChar('/') + part;
    if (QFileInfo(current).isSymLink()) return true;
  }
  return false;
}

QString qmlMainPath() {
  const QDir binDir(QCoreApplication::applicationDirPath());
  const QStringList candidates = {
    binDir.filePath(QStringLiteral("../share/luma/qml/Main.qml")),
    binDir.filePath(QStringLiteral("../host/qml/Main.qml")),
    QStringLiteral(LUMA_QML_MAIN)
  };
  for (const QString &candidate : candidates) {
    const QFileInfo info(candidate);
    if (info.exists() && !hasSymLinkInPath(candidate))
      return info.canonicalFilePath();
  }
  return QString();
}

bool configureLayerShell(QQuickWindow *window, const QVariantMap &theme) {
  LayerShellQt::Window *shell = LayerShellQt::Window::get(window);
  if (!shell) {
    qCritical() << "LayerShellQt no disponible: se aborta en vez de abrir una"
                << "ventana invisible a pantalla completa";
    return false;
  }
  const QScreen *screen = window->screen()
    ? window->screen() : QGuiApplication::primaryScreen();
  const QRect area = screen ? screen->geometry() : QRect(0, 0, 1920, 1080);
  const int windowPad = qMax(0, theme.value(QStringLiteral("inset")).toInt());
  const int glowPad = theme.value(QStringLiteral("borderGradientColors")).toList().size() >= 2
    ? 40 : 0;
  const int top = qMax(0, qMin(qRound(area.height() * 0.22) - windowPad - glowPad,
                               area.height() - window->height() - 20));

  // Igual que 0.1.4: ancla arriba, centra con margen izquierdo y cuelga la
  // tarjeta del 22% de la altura. Anclar las cuatro esquinas la estiraría.
  shell->setAnchors(LayerShellQt::Window::AnchorTop);
  shell->setLayer(LayerShellQt::Window::LayerTop);
  shell->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityOnDemand);
  shell->setActivateOnShow(false);
  shell->setScope(QStringLiteral("luma"));
  shell->setExclusiveZone(0);

  const auto updateGeometry = [window, shell, area, top]() {
    const int width = window->width();
    const int height = window->height();
    const int left = qMax(0, (area.width() - width) / 2);
    shell->setMargins(QMargins(left, top, 0, 0));
    shell->setDesiredSize(QSize(width, height));
  };
  updateGeometry();
  QObject::connect(window, &QQuickWindow::widthChanged, updateGeometry);
  QObject::connect(window, &QQuickWindow::heightChanged, updateGeometry);
  return true;
}

// Proveedor local de imágenes: resuelve el recurso bajo roots fijos y abre
// el fd con O_NOFOLLOW en cada petición; QML nunca ve una ruta del sistema.
class LumaImageProvider : public QQuickImageProvider {
 public:
  explicit LumaImageProvider(const HostBridge *bridge)
    : QQuickImageProvider(QQuickImageProvider::Image), m_bridge(bridge) {}

  QImage requestImage(const QString &id, QSize *size, const QSize &) override {
    QImage image;
    if (id.size() > 2048) {
      if (size) *size = QSize();
      return image;
    }
    if (id.startsWith(QStringLiteral("app/"))) {
      const QString path = m_bridge->appIconPath(id.mid(4));
      if (!path.isEmpty()) image = m_bridge->loadImage(path, 48);
    } else if (id.startsWith(QStringLiteral("file/"))) {
      QString encoded = id.mid(5);
      QString path = QUrl::fromPercentEncoding(encoded.toUtf8());
      if (!path.startsWith(QChar('/'))) path = encoded;
      image = m_bridge->loadImage(path, 640);
    }
    if (size) *size = image.size();
    return image;
  }

 private:
  const HostBridge *m_bridge;
};

}  // namespace

int main(int argc, char *argv[]) {
  scrubHostEnv();
  bool checkQml = false;
  for (int i = 1; i < argc; ++i) {
    const QByteArray arg(argv[i]);
    if (arg == "--version") {
      std::cout << "luma-host 0.2.0-dev\n";
      return 0;
    }
    if (arg == "--self-test") return HostBridge::selfTest();
    if (arg == "--check-qml") checkQml = true;
  }

  QTemporaryDir qmlIsolated;
  if (checkQml) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    // --check-qml nunca toca la configuración ni los archivos del usuario.
    if (qmlIsolated.isValid()) {
      qputenv("HOME", qmlIsolated.path().toUtf8());
      qputenv("XDG_CONFIG_HOME", qmlIsolated.path().toUtf8());
      qputenv("XDG_CACHE_HOME", qmlIsolated.path().toUtf8());
      qputenv("XDG_STATE_HOME", qmlIsolated.path().toUtf8());
      qputenv("XDG_DATA_HOME", (qmlIsolated.path() + QStringLiteral("/xdgdata")).toUtf8());
      qputenv("XDG_DATA_DIRS", QStringLiteral("/nonexistent").toUtf8());
      const QString apps = qmlIsolated.path() + QStringLiteral("/xdgdata/applications");
      QDir().mkpath(apps);
      QFile desktop(apps + QStringLiteral("/luma-qml.desktop"));
      if (desktop.open(QIODevice::WriteOnly))
        desktop.write("[Desktop Entry]\nType=Application\nName=Probe App\nExec=echo -n %u\n");
      const QString docs = qmlIsolated.path() + QStringLiteral("/Documents");
      QDir().mkpath(docs);
      QFile probe(docs + QStringLiteral("/probe.txt"));
      if (probe.open(QIODevice::WriteOnly)) probe.write("luma-qml-probe\n");
      QFile image(docs + QStringLiteral("/probe.png"));
      if (image.open(QIODevice::WriteOnly)) {
        image.write(QByteArray::fromHex(
          "89504e470d0a1a0a0000000d4948445200000002000000030802000000368849d6"
          "0000000d49444154789c63f8cfc08086003ed405fb913349ec0000000049454e44ae426082"));
      }
    }
  }

  if (!checkQml) qputenv("QT_QPA_PLATFORM", "wayland");

  QGuiApplication app(argc, argv);
  app.setOrganizationName(QStringLiteral("Angel-JASG"));
  app.setApplicationName(QStringLiteral("Luma"));

  const QString path = qmlMainPath();
  if (path.isEmpty()) {
    qCritical() << "no se encontró host/qml/Main.qml (sin symlinks)";
    return 1;
  }

  HostBridge bridge;
  QQmlApplicationEngine engine;
  engine.rootContext()->setContextProperty(QStringLiteral("LumaHost"), &bridge);
  engine.addImageProvider(QStringLiteral("luma"), new LumaImageProvider(&bridge));
  QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                   []() { QCoreApplication::exit(1); }, Qt::QueuedConnection);
  engine.load(QUrl::fromLocalFile(path));
  if (engine.rootObjects().isEmpty()) return 1;

  auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
  if (!window) {
    qCritical() << "la raíz QML no es una Window";
    return 1;
  }
  if (checkQml) {
    QVariant integrated = false;
    if (!QMetaObject::invokeMethod(window, "integrationCheck",
                                   Q_RETURN_ARG(QVariant, integrated))
        || !integrated.toBool()) {
      qCritical() << "integración QML falló: búsqueda, preview, ajustes, apps, calc o divisas";
      return 1;
    }
    std::cout << "luma-host: QML ok (búsqueda, preview, ajustes, apps, calc y divisas)\n";
    return 0;
  }
  // Usar el tema ya resuelto por Main.qml, no el mapa crudo del bridge.
  if (!configureLayerShell(window, window->property("theme").toMap())) return 1;
  window->show();
  return app.exec();
}
