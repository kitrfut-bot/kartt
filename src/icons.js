import {blocks} from './world.js'

const svg = body => `<svg aria-hidden="true" viewBox="0 0 64 64" fill="currentColor" stroke-linejoin="round" stroke-linecap="round">${body}</svg>`
const icons = {
  pause:'<rect x="13" y="9" width="15" height="47" rx="3" transform="rotate(-1 13 9)"/><rect x="37" y="9" width="15" height="47" rx="3" transform="rotate(1 37 9)"/>',
  sound:'<path d="M5 23 16 23 32 10Q36 7 36 12V53Q36 57 32 54L16 42H5Z"/><path d="M44 22Q52 32 44 42M52 13Q68 32 52 51" fill="none" stroke="currentColor" stroke-width="5.8"/>',
  muted:'<path d="M4 23H16L31 10Q35 7 35 12V53Q35 57 31 54L16 42H4Z"/><path d="M44 24 59 40M59 24 44 40" fill="none" stroke="currentColor" stroke-width="5.6"/>',
  help:'<path d="M13 21C12 3 50-1 52 19 54 34 36 32 37 40L37 43H25V38C25 28 40 27 39 20 38 13 26 14 25 22Z"/><circle cx="31" cy="53" r="6.7"/>',
  close:'<path d="M14 14 50 50M50 14 14 50" fill="none" stroke="currentColor" stroke-width="11"/>',
  arrow:'<path d="M7 45 29 16Q32 12 35 16L57 45Q59 49 54 49H10Q5 49 7 45"/>',
  jump:'<path d="M7 31 30 6Q32 4 34 6L57 31Q59 34 55 34H42V46H22V34H9Q5 34 7 31M22 51H42V58H22Z"/>',
  pick:`<g stroke="#603821" stroke-width="2.7">
    <path d="M6 50 40 17 48 24 13 58 7 58Z" fill="#ad592a"/>
    <path d="M11 53 42 22" stroke="#e89242" stroke-width="4"/>
    <path d="M6 50 40 17 48 24 13 58 7 58Z" fill="none"/>
    <path d="m43 17 7-7 6 6-7 8" fill="#d2803b"/>
    <path d="M12 7 24 6 37 9 41 13 45 12 53 20 52 25 56 31 58 44 56 55 51 43 42 32 38 32 31 25 31 20 22 13Z" fill="#8995a0"/>
    <path d="M15 8 24 8 36 11 32 17 23 12ZM46 29 51 26 54 32 56 47 52 37Z" stroke="none" fill="#d5e0df"/>
    <path d="M32 21 41 13 52 22 42 32Z" fill="#65727c"/>
    <path d="m38 20 3-3 7 6-3 3" stroke="none" fill="#ced4d2"/>
  </g>`,
  bag:`<g stroke="#5c321d" stroke-width="2.6">
    <path d="M22 15V9C22 2 42 2 42 9V15H36V10H28V15Z" fill="#954829"/>
    <path d="M13 32 6 33 4 51 15 54M50 31 58 32 60 50 50 54" fill="#b56432"/>
    <path d="M11 52 12 26Q12 13 24 13H41Q52 13 52 26L54 52Q54 59 45 59H20Q11 59 11 52Z" fill="#a64f29"/>
    <path d="M15 26H48V52Q46 56 40 56H20Q14 55 15 52Z" fill="#dc813e" stroke="none"/>
    <path d="M10 25Q11 12 22 11H42Q54 12 54 26L50 35 33 39 15 35Z" fill="#ed9d4b"/>
    <path d="M14 25Q15 15 22 15H42Q50 16 50 25" fill="none" stroke="#ffcb78"/>
    <path d="M18 39 46 39 46 53 18 53Z" fill="#f2a755"/>
    <path d="M18 39 26 44H39L46 39" fill="none" stroke-width="1.7"/>
    <path d="M27 28H37V45H27Z" fill="#8f4927"/>
    <path d="M26 33H38V40H26Z" fill="#ffcf57"/>
  </g>`,
}
export const icon = name => svg(icons[name])

const art = {
  grass:`<path fill="#598b32" d="M4 18 32 31 60 18V30L54 31 50 36 46 36 42 40 37 40 32 44 24 38 20 39 17 34 11 33 4 30Z"/>
    <path fill="#8fc942" d="M5 19 32 33 59 19 59 26 51 30 49 33 44 33 40 37 36 37 32 41 28 36 22 35 18 32 15 33 11 29 5 27Z"/>
    <path d="m10 38 6 3m6 4 4 2m14 0 6-4m6-7 4-2" stroke="#e6a769" stroke-width="3"/>`,
  log:`<path d="m10 25 1 23m7-16-1 10 1 8m8-17v20m15-17-1 15m7-22v14m7-18v23" fill="none" stroke="#703c20" stroke-width="2.7"/>
    <path d="M14 19 32 10 51 19 32 28ZM24 19 32 15 41 19 32 23Z" fill="none" stroke="#a46032" stroke-width="2.4"/>`,
  stone:`<path d="m4 20 18 17 10 23V33Zm29 27 19-12-6 16-14 8Z" fill="#eeeeea" opacity=".42"/>
    <path d="M12 32 21 36 17 40 12 38ZM38 38 44 34 48 37 39 42ZM19 46 24 47 23 50 19 49Z" opacity=".34"/>`,
  leaves:`<path d="M5 23 16 28 11 36ZM15 33 27 33 23 45ZM11 42 21 43 14 49ZM44 35 55 25 54 38ZM49 44 58 36 54 45ZM34 43 43 39 37 51Z" fill="#305f28" opacity=".6"/>
    <path d="M6 21 17 25 11 31ZM19 34 28 33 23 40ZM37 32 48 26 45 35ZM41 45 48 39 44 49Z" fill="#b1dc53"/>`,
  planks:`<path d="M5 27 32 41 59 27M5 36 32 50 59 36M14 14 41 28M22 10 50 23" stroke="#884728" stroke-width="2.5" fill="none"/>
    <path d="M5 30 32 44 59 30M5 39 32 53 59 39" stroke="#f7c577" stroke-width="2" fill="none"/>`,
  brick:`<path d="M4 28 32 42 60 28M4 37 32 51 60 37M14 14 41 28M23 9 51 23M18 26V35M44 27V36M51 33V42M23 38V47M12 32V41M45 45V54M17 43V52M31 14 22 19M44 12 36 17" stroke="#ffe3b5" stroke-width="2" fill="none"/>`,
  water:'<path d="M8 30 21 36M13 43 24 49M38 44 52 37M49 46 57 42" stroke="#c4ffff" stroke-width="3"/>',
}
const plus = '<path fill="#65b742" stroke="#fffef0" stroke-width="3.5" d="M44 34H55V43H64V54H55V64H44V54H34V43H44Z"/>'
export function blockIcon(type,place=false) {
  const [,top,side] = blocks[type]
  return svg(`<g transform="${place?'translate(0 -1) scale(.94)':''}">
    <path fill="${side}" d="M4 19 32 5 60 19V46L32 60 4 46Z"/>
    <path fill="${top}" d="M4 19 32 5 60 19 32 33Z"/>
    ${art[type]??''}
    <path fill="#4c220d" opacity=".21" d="M32 33 60 19V46L32 60Z"/>
    <path d="M5 19 32 33 59 19M32 33V59" stroke="#593620" opacity=".65" fill="none" stroke-width="1.5"/>
    <path fill="none" stroke="#56351f" stroke-width="2.4" d="M4 19 32 5 60 19V46L32 60 4 46Z"/>
    </g>${place?plus:''}`)
}
