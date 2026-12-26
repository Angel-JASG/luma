// Servicios del anfitrión F1 para QML: entorno, rutas, argv y archivos.
// Sin Quickshell, sin shell y con topes de tamaño y tiempo.

#ifndef LUMA_HOST_BRIDGE_HPP
#define LUMA_HOST_BRIDGE_HPP

#include <QHash>
#include <QImage>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>

class HostBridge : public QObject {
  Q_OBJECT
 public:
  explicit HostBridge(QObject *parent = nullptr);

  Q_INVOKABLE QString env(const QString &name) const;
  Q_INVOKABLE QString configHome() const;
  Q_INVOKABLE QString cacheHome() const;
  Q_INVOKABLE QString stateHome() const;
  Q_INVOKABLE QString runtimeDir() const;
  Q_INVOKABLE QStringList searchRoots() const;
  Q_INVOKABLE QVariantMap config() const;
  Q_INVOKABLE QVariantMap theme() const;
  Q_INVOKABLE QString resolveThemeBackground(const QString &id,
                                             const QString &image) const;
  Q_INVOKABLE QString localTime(const QString &zone) const;
  Q_INVOKABLE QVariantList desktopApps() const;
  // Sólo para el proveedor de imágenes local; no se exponen a QML.
  QString appIconPath(const QString &id) const;
  QImage loadImage(const QString &path, int maxDim = 512) const;

  Q_INVOKABLE QVariantMap run(const QStringList &argv,
                              int timeoutMs = 6000,
                              int maxBytes = 65536) const;
  Q_INVOKABLE bool openPath(const QString &path) const;
  Q_INVOKABLE bool launchApp(const QString &id) const;
  Q_INVOKABLE QVariantMap readText(const QString &path,
                                   int maxBytes = 65536) const;
  Q_INVOKABLE QVariantMap writeText(const QString &path,
                                    const QString &text) const;

  // Sólo para verificación local; no se expone a QML.
  static int selfTest();

 private:
  static bool checkArgs(const QString &prog, const QStringList &args,
                        const QStringList &roots);
  QStringList allowedRoots() const;
  QStringList previewRoots() const;
  bool pathAllowed(const QString &path, QString *canonical = nullptr) const;
  bool readPathAllowed(const QString &path, QString *canonical = nullptr) const;
  QStringList assetRoots() const;
  mutable QHash<QString, QString> m_iconCache;
};

#endif  // LUMA_HOST_BRIDGE_HPP
