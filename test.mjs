import assert from 'node:assert/strict'
import { runInNewContext } from 'node:vm'
import { LuauState } from 'luau-web'
import { modules, read } from './build.mjs'
const vm = await LuauState.createAsync()
const load = name => read(name + '.luau')
const compile = (src, name) => vm.loadstring(src, name, true)
try {
  for (const file of [...modules, 'Skyline.server', 'Timer.client', 'Tests', 'Suite']) {
    compile(load(file), file)
  }
  const shared = modules.filter(n => n !== 'World').map(name => 'local ' + name + ' = (function()\n' + load(name) + '\nend)()').join('\n')
  for (const name of ['Tests', 'Suite']) {
    const source = load(name).replace(/^local (\w+) = require\("\.\/\1"\)$/gm, '')
    await compile(shared + '\n' + source, name)()
  }
  const fixture = load('Smoke')
    .replace('-- MODULES', () => shared + '\nlocal World = (function()\n' + load('World') + '\nend)()')
    .replace('-- SERVER', () => load('Skyline.server'))
    .replace('-- CLIENT', () => load('Timer.client'))
  await compile(fixture, 'simulation')()
  // Check every preset against the actual Luau course validator.
  const html = read('CourseStudio.html')
  const logic = html.split('<script id="logic">')[1].split('</script>')[0]
  const editor = runInNewContext(logic + '\n;({defaults, moduleText, draft})')
  for (const [i, course] of editor.defaults.entries()) {
    const text = editor.moduleText(course)
    const check = shared + '\nlocal out = (function()\n' + text + '\nend)()\n' +
      'Layout.validate(out)\nassert(not out.saveRecords)\n' +
      'local original = Courses.courses['+(i+1)+']\nlocal copy = out.courses[1]\n' +
      'assert(#original.route == #copy.route)\n' +
      'for j,p in ipairs(original.route) do assert(p[1] == copy.route[j][1] and p[2] == copy.route[j][2]) end\n' +
      'for _,key in ipairs({"title","id","stride","width","depth"}) do assert(original[key] == copy[key]) end\n' +
      'for j,v in ipairs(original.accent) do assert(v == copy.accent[j]) end'
    await compile(check, 'export')()
  }
  const preset = editor.defaults[0]
  for (const change of [{route:[]}, {route:[[0,0],[0,3]]}, {title:'bad"name'}, {width:3}, {id:'bad/id'}, {stride:15}]) {
    assert.throws(() => editor.moduleText({...preset, ...change}))
  }
  console.log('Editor presets and export checks passed')
} finally {
  vm.destroy()
}
