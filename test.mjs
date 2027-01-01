import assert from 'node:assert/strict'
import { runInNewContext } from 'node:vm'
import { LuauState } from 'luau-web'
import { build, modules, read } from './build.mjs'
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
  for (const setup of ['Courses.racersPassThrough = false',
    'Courses.racersPassThrough = true; groups.ObbyRelayRacers = true']) {
    const fallback = fixture.replace('-- STORAGE_SETUP',setup)
    await compile(fallback + '\nassert(collidable.ObbyRelayRacers == nil)', 'collision-fallback')()
  }
  const passThrough = fixture.replace('-- STORAGE_SETUP','Courses.racersPassThrough = true')
  await compile(passThrough + '\nassert(collidable.ObbyRelayRacers == false)', 'collision-groups')()
  // Reuse the same Roblox doubles, but independently control every storage callback.
  const [setup, scenario] = load('Lifecycle').split('-- RUN_SCENARIO')
  assert.ok(scenario && fixture.includes('-- STORAGE_SETUP') && fixture.includes('-- RACE_SCENARIO'))
  const delayed = fixture.split('-- RACE_SCENARIO')[0].replace('-- STORAGE_SETUP', () => setup)
  await compile(delayed + '\n' + scenario, 'lifecycle')()
  // Check every preset against the actual Luau course validator.
  const html = read('CourseStudio.html')
  const logic = html.split('<script id="logic">')[1].split('</script>')[0]
  const editor = runInNewContext(logic + '\n;({defaults, moduleText, placeText, draft, readDraft, appendDraft, problems, gateFit})')
  const template = html.split('<script type="text/plain" id="place-template">')[1].split('</script>')[0]
  function verifyPlace(input) {
    const text = editor.moduleText(input)
    const xml = editor.placeText(input, template)
    assert.equal(xml, build(text), 'Studio export must match the command-line builder')
    assert.ok(!xml.includes('@@OBBYRELAY_COURSES@@'))
    return text
  }
  assert.throws(()=>editor.placeText(editor.defaults[0], ''))
  assert.throws(()=>editor.placeText(editor.defaults[0], template + template))
  // The installed Courses module may contain a custom route, independently
  // of the bundled editor presets. Compare exports with the selected inputs.
  const literal = value => Array.isArray(value)
    ? '{' + value.map(literal).join(',') + '}'
    : JSON.stringify(value)
  for (const course of editor.defaults) {
    const expected = '{' + Object.entries(course).map(([key, value]) =>
      key + '=' + literal(value)).join(',') + '}'
    const text = verifyPlace(course)
    const check = shared + '\nlocal out = (function()\n' + text + '\nend)()\n' +
      'Layout.validate(out)\nassert(not out.saveRecords)\n' +
      'local original = '+expected+'\nlocal copy = out.courses[1]\n' +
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
  assert.equal(editor.readDraft(preset).length, 1)
  const pack = courses => ({version:1,courses})
  const reversed = [...editor.defaults].reverse()
  const original = [preset]
  const merged = editor.appendDraft(original,pack(reversed.slice(0,2)))
  assert.equal(original.length,1)
  assert.deepEqual(merged.map(c=>c.id),[preset.id,reversed[0].id,reversed[1].id])
  verifyPlace(pack(merged))
  assert.equal(editor.appendDraft(merged,preset),null)
  assert.equal(editor.problems(editor.appendDraft(original,preset))[0].field,'id')
  assert.throws(()=>editor.appendDraft(original,{version:1,courses:[]}))
  for (const count of [2,3]) {
    const project = pack(reversed.slice(0,count))
    const source = verifyPlace(JSON.parse(JSON.stringify(project)))
    await compile(shared + '\nlocal out=(function()\n' + source + '\nend)()\n' +
      'Layout.validate(out)\nassert(not out.saveRecords and #out.courses == '+count+')\n' +
      'local ids = ' + literal(project.courses.map(c=>c.id)) + '\n' +
      'for i,course in ipairs(out.courses) do assert(course.id == ids[i]) end',
      'multi-export')()
  }
  for (const invalid of [pack([]),pack([preset,preset]),pack([...reversed,preset]),
      {version:2,courses:[preset]},pack([preset,{...reversed[0],route:[[0,0],[0,9]]}])]) {
    assert.throws(()=>editor.moduleText(invalid))
    assert.throws(()=>editor.placeText(invalid,template))
  }
  const [problem] = editor.problems([preset,{...reversed[0],route:[[0,0],[0,9]]}])
  assert.equal(problem.lane,1)
  assert.equal(problem.field,'y')
  assert.equal(problem.gate,1)
  const custom = {...preset, title:'Ledge', id:'ledge_1', route:[[0,0],[2,1]]}
  // Compare the proposed edit to every valid whole-stud alternative.
  for (const next of [null,[12,4],[-15,-7],[22,5],[0,-11]]) {
    const route = [[0,0],[25,-10],...(next?[next]:[])]
    const c = {...custom,width:9,route}
    const fit = editor.gateFit(c,1)
    const candidates = []
    for(let x=-22;x<=22;x++)for(let y=-8;y<=50;y++){
      route[1]=[x,y]
      if(!editor.problems([c]).length)candidates.push([x,y])
    }
    const distance = ([x,y])=>(x-25)**2+(y+10)**2
    candidates.sort((a,b)=>distance(a)-distance(b))
    assert.deepEqual(fit?[fit.x,fit.y]:null,candidates[0]??null)
  }
  assert.equal(editor.gateFit(custom,0),null)
  const generated = verifyPlace(custom)
  // Execute both simulated race suites with the minimal exported course.
  const replaceConfig = src => {
    assert.ok(src.includes(load('Courses')))
    return src.replace(load('Courses'), () => generated)
  }
  await compile(replaceConfig(fixture), 'custom-game')()
  await compile(replaceConfig(delayed + '\n' + scenario), 'custom-storage')()
  console.log('Editor draft, targeted validation and 1-3 course module and place exports passed')
} finally {
  vm.destroy()
}
