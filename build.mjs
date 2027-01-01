import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

export const modules = ['Relay', 'Courses', 'Layout', 'Records', 'Storage', 'Session', 'World']
export const read = file => readFileSync(new URL(file, import.meta.url), 'utf8').replaceAll('\r\n', '\n')
function item(type, name, body = '', file) {
  let source = ''
  if (file) {
    const code = read(file).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
    source = '<ProtectedString name="Source">' + code + '</ProtectedString>'
  }
  return '<Item class="' + type + '" referent="RBX' + name + '"><Properties><string name="Name">' +
    name + '</string>' + source + '</Properties>' + body + '</Item>\n'
}

export function build() {
  const server = modules.map(n => item('ModuleScript', n, '', n + '.luau')).join('') +
    item('Script', 'Skyline', '', 'Skyline.server.luau')
  const client = item('LocalScript', 'Timer', '', 'Timer.client.luau')
  return '<roblox version="4"><External>null</External><External>nil</External>\n' +
    item('Workspace','Workspace') + item('ServerScriptService','ServerScriptService',server) +
    item('StarterPlayer','StarterPlayer',item('StarterPlayerScripts','StarterPlayerScripts',client)) +
    '</roblox>\n'
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const xml = build()
  if (process.argv.includes('--check')) {
    if (read('Skyline.rbxlx') !== xml) throw Error('Run node build.mjs and commit Skyline.rbxlx')
    console.log('Place matches source')
  } else {
    writeFileSync(new URL('Skyline.rbxlx', import.meta.url), xml)
    console.log('Built Skyline.rbxlx')
  }
}
