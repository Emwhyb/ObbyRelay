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
} finally {
  vm.destroy()
}
