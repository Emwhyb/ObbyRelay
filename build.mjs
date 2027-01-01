import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

export const modules = ['Relay', 'Courses', 'Layout', 'Records', 'Storage', 'Session', 'World']
export const read = file => readFileSync(new URL(file, import.meta.url), 'utf8').replaceAll('\r\n', '\n')
function item(type, name, body = '', scriptSource) {
  let source = ''
  if (scriptSource !== undefined) {
    const code = scriptSource.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
    source = '<ProtectedString name="Source">' + code + '</ProtectedString>'
  }
  return '<Item class="' + type + '" referent="RBX' + name + '"><Properties><string name="Name">' +
    name + '</string>' + source + '</Properties>' + body + '</Item>\n'
}

export function build(courses = read('Courses.luau')) {
  const server = modules.map(n => item('ModuleScript', n, '', n === 'Courses' ? courses : read(n + '.luau'))).join('') +
    item('Script', 'Skyline', '', read('Skyline.server.luau'))
  const client = item('LocalScript', 'Timer', '', read('Timer.client.luau'))
  return '<roblox version="4"><External>null</External><External>nil</External>\n' +
    item('Workspace','Workspace') + item('ServerScriptService','ServerScriptService',server) +
    item('StarterPlayer','StarterPlayer',item('StarterPlayerScripts','StarterPlayerScripts',client)) +
    '</roblox>\n'
}

// Keep Course Studio self-contained. XML escaping in item() also prevents
// script contents from terminating the inert HTML template element.
export function withTemplate(html) {
  const start = '<script type="text/plain" id="place-template">'
  const end = '</script>'
  const [before, rest, duplicate] = html.split(start)
  if (!rest || duplicate !== undefined || !rest.includes(end)) throw Error('Expected a single place template')
  const template = build('@@OBBYRELAY_COURSES@@')
  if (template.split('@@OBBYRELAY_COURSES@@').length !== 2 || /<\/script/i.test(template))
    throw Error('Unexpected place template contents')
  return before + start + template + rest.slice(rest.indexOf(end))
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const xml = build()
  const html = read('CourseStudio.html')
  const editor = withTemplate(html)
  if (process.argv.includes('--check')) {
    if (read('Skyline.rbxlx') !== xml) throw Error('Run node build.mjs and commit Skyline.rbxlx')
    if (editor !== html) throw Error('Run node build.mjs and commit CourseStudio.html')
    console.log('Place and offline editor match source')
  } else {
    writeFileSync(new URL('Skyline.rbxlx', import.meta.url), xml)
    if (editor !== html) writeFileSync(new URL('CourseStudio.html', import.meta.url), editor)
    console.log('Built Skyline.rbxlx and embedded the offline place template')
  }
}
