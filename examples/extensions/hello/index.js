// Extensión de ejemplo. No usa process ni network: solo devuelve filas.
module.exports = {
  onQuery: function(text) {
    if (text.toLowerCase().indexOf("hello") !== 0) return []
    return [{
      title: "Hello, " + text,
      subtitle: "extensión de ejemplo",
      value: "hello",
      item: { text: text }
    }]
  },

  onActivate: function(item, api) {
    api.log("Hello activate", item.item && item.item.text)
  }
}
