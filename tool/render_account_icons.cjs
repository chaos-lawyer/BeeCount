// Rebuild the bundled artwork with Node and sharp (development only).
// Lucide v1.17.0 paths and license are checked in under tool/vendor/lucide.
const { writeFileSync, copyFileSync } = require('node:fs')
const path = require('node:path')
const sharp = require('sharp')
const lucide = require('./vendor/lucide/lucide.min.js')

const palette = {
  mint: ['#DDF4E8', '#137854'],
  honey: ['#FFF0BC', '#916009'],
  peach: ['#FFEADF', '#B85629'],
  violet: ['#EFE9FC', '#7150AC'],
  blue: ['#E1EEFC', '#336BB0'],
  teal: ['#D7F3F2', '#0F7774'],
  rose: ['#FCE5E5', '#B34552'],
}
const icons = {
  cash: ['Banknote', 'mint'],
  vip: ['Crown', 'honey'],
  meal: ['Utensils', 'peach'],
  haircut: ['Scissors', 'violet'],
  transit: ['BusFront', 'blue'],
  medical: ['HeartPulse', 'rose'],
  laundry: ['WashingMachine', 'blue'],
  topup: ['TicketPlus', 'teal'],
  gift: ['Gift', 'rose'],
  shopping: ['ShoppingBag', 'honey'],
  fuel: ['Fuel', 'peach'],
  fitness: ['Dumbbell', 'violet'],
  parking: ['CircleParking', 'teal'],
}

// The pickers already clip WebP tiles. The stand-alone cash type SVG
// supplies its own matching corners. All glyphs use Lucide's 24-unit grid.
function render(name, tone, rounded = false) {
  const [background, color] = palette[tone]
  const nodes = lucide[name].map(([tag, props]) => {
    const attrs = Object.entries(props).map(([k, v]) => k + '="' + v + '"')
    return '    <' + tag + ' ' + attrs.join(' ') + '/>'
  })
  return [
    '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 32 32">',
    '  <rect width="32" height="32"' + (rounded ? ' rx="8.32"' : '') + ' fill="' + background + '"/>',
    '  <g transform="translate(4 4)" stroke="' + color + '" fill="none" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">',
    ...nodes, '  </g>', '</svg>', '',
  ].join('\n')
}

async function main() {
  const dest = path.join(__dirname, '../assets/icons')
  const web = process.argv[2] && path.resolve(process.argv[2])
  const cash = render(...icons.cash, true)
  writeFileSync(path.join(dest, 'cash.svg'), cash)
  if (web) {
    writeFileSync(path.join(web, 'cash.svg'), cash)
    copyFileSync(path.join(__dirname, 'vendor/lucide/LUCIDE-LICENSE'), path.join(web, 'LUCIDE-LICENSE.txt'))
  }
  for (const [key, spec] of Object.entries(icons)) {
    const data = await sharp(Buffer.from(render(...spec))).webp({ lossless: true }).toBuffer()
    writeFileSync(path.join(dest, 'account_brands', key + '.webp'), data)
    if (web) writeFileSync(path.join(web, 'brands', key + '.webp'), data)
  }
}

main().catch(error => { console.error(error); process.exitCode = 1 })
