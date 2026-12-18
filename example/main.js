const display = document.querySelector('main')
document.querySelector('#sales').onclick = async () => {
  display.textContent = (await import('./sales.js')).summary()
}
document.querySelector('#stock').onclick = async () => {
  display.textContent = (await import('./stock.js')).summary()
}
