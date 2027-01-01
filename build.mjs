import { readFileSync, writeFileSync } from 'node:fs'
function item(type, name, body = '', file) {
  let source = ''
  if (file) {
    const code = readFileSync(file, 'utf8').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
    source = '<ProtectedString name="Source">' + code + '</ProtectedString>'
  }
  return '<Item class="' + type + '" referent="RBX' + name + '"><Properties><string name="Name">' + name + '</string>' + source + '</Properties>' + body + '</Item>\n'
}
const server = item('ModuleScript','Relay','','Relay.luau') + item('Script','Skyline','','Skyline.server.luau')
const client = item('LocalScript','Timer','','Timer.client.luau')
writeFileSync('Skyline.rbxlx','<roblox version="4"><External>null</External><External>nil</External>\n' +
  item('Workspace','Workspace') + item('ServerScriptService','ServerScriptService',server) +
  item('StarterPlayer','StarterPlayer',item('StarterPlayerScripts','StarterPlayerScripts',client)) + '</roblox>\n')
