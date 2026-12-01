import QtQuick
import Quickshell.Io
import "core/Locale.js" as Locale

// Luma's own string catalogs. Omarchy's Commons.Translations always follows the
// shell's language, which on a fresh install is English even when the system
// locale is Spanish; Luma wants the system locale as its fallback, so it reads
// the catalogs itself. Per key the most specific catalog wins: exact code,
// then base language, then English.
QtObject {
  id: stringsRoot

  property string language: "en"

  readonly property string baseLanguage: Locale.baseCode(stringsRoot.language)
  readonly property string directory: String(Qt.resolvedUrl("i18n/")).replace("file://", "")

  readonly property var english: stringsRoot.parse(englishFile.text())
  readonly property var base: stringsRoot.parse(baseFile.text())
  readonly property var full: stringsRoot.parse(languageFile.text())

  function parse(raw) {
    try {
      var value = JSON.parse(String(raw || ""))
      return value && typeof value === "object" ? value : ({})
    } catch (e) {
      return ({})
    }
  }

  function t(key, fallback) {
    return Locale.translate([stringsRoot.full, stringsRoot.base, stringsRoot.english], key, fallback)
  }

  property FileView englishFile: FileView {
    path: stringsRoot.directory + "en.json"
    printErrors: false
    watchChanges: true
  }

  property FileView baseFile: FileView {
    path: stringsRoot.baseLanguage === "en" ? "" : stringsRoot.directory + stringsRoot.baseLanguage + ".json"
    printErrors: false
    watchChanges: true
  }

  property FileView languageFile: FileView {
    path: (stringsRoot.language === "en" || stringsRoot.language === stringsRoot.baseLanguage)
      ? "" : stringsRoot.directory + stringsRoot.language + ".json"
    printErrors: false
    watchChanges: true
  }
}
