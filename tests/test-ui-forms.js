// Execute the production QML handlers; no duplicated form implementation.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const modelModule = {exports: {}};
new Function('module', fs.readFileSync(path.join(__dirname, '../lib/Model.js'), 'utf8').replace(/^\.pragma library\s*/m, ''))(modelModule);
const Model = modelModule.exports;
function load(file, root, ids = {}) {
  const context = {root, Model, I18n: {t: key => key}, i18nRevision: 0, Qt: {callLater: fn => fn()}, feedback: {reveal() {}}, ...ids};
  vm.createContext(context);
  const source = fs.readFileSync(path.join(__dirname, '..', file), 'utf8');
  for (const match of source.matchAll(/^  function (\w+)\(([^)]*)\) \{([\s\S]*?)^  \}/gm)) {
    vm.runInContext(`function ${match[1]}(${match[2]}) {${match[3]}\n}`, context);
    root[match[1]] = context[match[1]];
  }
  return root;
}
const input = text => ({text, clear() {this.text = '';}, forceActiveFocus() {}});
const base = () => ({pending: false, tr: key => key});
{
  const name = input(''), url = input('');
  let sends = 0, done, fail;
  const root = load('ui/SubscriptionsView.qml', {...base(), showAddForm: true, service: {
    addSubscription(n, u, ok, error) {sends++; done = ok; fail = error; assert.equal(url.text, u);}
  }}, {subNameInput: name, subUrlInput: url, addToggle: input('')});
  root.submit(); assert.equal(root.errorKey, 'subscriptions.missingUrl'); assert.equal(sends, 0);
  name.text = 'Fixture';
  for (const [invalid, reason] of [['invalid', 'urlScheme'], ['file:///tmp/sub', 'urlScheme'],
    ['https://', 'invalidUrl'], ['https://?token', 'invalidUrl'], ['http://:443/path', 'invalidUrl'],
    ['https://bad host', 'urlSpace'], ['https://example.invalid/' + 'x'.repeat(2048), 'urlLong']]) {
    url.text = invalid; root.submit(); assert.equal(root.errorKey, 'subscriptions.' + reason);
    assert.equal(url.text, invalid);
  }
  assert.equal(sends, 0);
  url.text = 'https://example.invalid/sub'; name.text = 'x'.repeat(257); root.submit(); assert.equal(root.errorKey, 'form.nameTooLong');
  name.text = 'Fixture'; root.submit(); assert.equal(root.pending, true); root.submit(); assert.equal(sends, 1);
  root.cancelForm(); assert.equal(root.showAddForm, true, 'Pending form cannot be cleared');
  fail(); assert.equal(root.pending, false); assert.equal(url.text, 'https://example.invalid/sub'); assert.equal(root.errorKey, 'subscriptions.addFailed');
  root.submit(); done(); assert.equal(url.text, ''); assert.equal(name.text, ''); assert.equal(root.showAddForm, false);
  root.showAddForm = true; name.text = 'Discard'; url.text = 'Discard'; root.cancelForm(); assert.equal(url.text, ''); assert.equal(name.text, '');
}
{
  const area = input(''); let done, fail, sends = 0;
  const root = load('ui/ServersView.qml', {...base(), showImportBox: true, service: {
    importServers(text, ok, error) {sends++; done = ok; fail = error;}
  }}, {importArea: area, importToggleBtn: input('')});
  root.submit(); assert.equal(root.noticeKey, 'form.required'); assert.equal(sends, 0);
  area.text = 'unrecognized text'; root.submit(); fail({code: 'invalid_argument'});
  assert.equal(root.showImportBox, true); assert.equal(area.text, 'unrecognized text'); assert.equal(root.noticeKey, 'servers.invalidImport');
  root.submit(); done(); assert.equal(root.showImportBox, false); assert.equal(area.text, ''); assert.equal(root.noticeKey, 'servers.imported');
}
{
  const name = input('Fixture'), area = input(''); let done, fail, sends = 0;
  const root = load('ui/CustomConfigView.qml', {...base(), current: true, showImportForm: true, service: {customConfigs: [],
    importCustom(n, text, ok, error) {sends++; done = ok; fail = error;}
  }}, {customNameInput: name, customTextArea: area, importToggle: input('')});
  for (const invalid of ['{', 'null', '[]', '"value"', '1']) {
    area.text = invalid; root.submit(); assert.equal(root.noticeKey, 'custom.invalidJson');
  }
  assert.equal(sends, 0);
  area.text = '{}'; name.text = 'a/b'; root.submit(); assert.equal(root.noticeKey, 'custom.invalidName');
  name.text = 'x'.repeat(129); root.submit(); assert.equal(root.noticeKey, 'custom.invalidName');
  name.text = 'a_b'; root.service.customConfigs = [{name:'a/b',id:'legacy'}];
  root.submit(); assert.equal(root.noticeKey,'custom.nameConflict'); assert.equal(sends,0);
  name.text = 'Fixture';
  area.text = '{"outbounds":[]}'; root.submit(); fail({code: 'invalid_argument'});
  assert.equal(root.noticeKey, 'custom.invalidConfig'); assert.equal(root.showImportForm, true); assert.equal(area.text, '{"outbounds":[]}');
  root.submit(); done(); assert.equal(root.showImportForm, false); assert.equal(area.text, ''); assert.equal(name.text, '');
}
{
  const mtu = input('abc'), cidr = input('bad subnet\n2001:db8::/32'); let values, done, fail;
  const root = load('ui/SettingsView.qml', {...base(), mtuVal: 1420, hasDnsLockdownCap: false, canEdit: false, service: {
    setSettings(payload, ok, error) {values = payload; done = ok; fail = error;}
  }}, {mtuInput: mtu, cidrEdit: cidr});
  root.submit(); assert.equal(values, undefined); assert.equal(root.saveNotice, undefined);
  root.canEdit = true;
  root.submit(); assert.equal(values, undefined); assert.equal(root.saveNotice, 'settings.invalidMtu');
  for (const invalid of ['', '575', '9001', '1400.5', '1e3']) {mtu.text = invalid; root.submit(); assert.equal(values, undefined);}
  mtu.text = '1400'; root.submit(); assert.equal(values.mtu, 1400);
  assert.deepEqual(Array.from(values.routeExcludeAddress), ['bad subnet', '2001:db8::/32'], 'Backend validates every CIDR; none silently disappear');
  assert.equal('dnsLeakLockdown' in values, false);
  fail({code: 'invalid_argument'}); assert.equal(root.saveNotice, 'settings.invalid'); assert.equal(cidr.text, 'bad subnet\n2001:db8::/32');
  root.submit(); done(); assert.equal(root.saveNotice, 'settings.saved');
}
{
  const area = input(''); let reject;
  const root = load('ui/RulesView.qml', {...base(), canWrite: true, service: {
    setRules(text, priority, ok, error) { assert.equal(text, area.text); reject = error; }
  }}, {rulesTextEdit: area});
  for (const [value, key, line] of [
    ['# note\r\n\r\n! proxy domain a.invalid # note\r\nproxy domain # missing', 'rules.fields', 4],
    ['! direct domain a.invalid\nunknown domain b.invalid', 'rules.action', 2],
    ['proxy port 99999', 'rules.invalid'],
    ['direct process_name a value with spaces', 'rules.invalid'],
    ['#' + 'x'.repeat(262144), 'rules.long']
  ]) {
    area.text = value;
    root.save();
    assert.equal(root.statusNotice, 'operation.pending');
    reject({code: 'invalid_argument'});
    assert.equal(root.statusNotice, key);
    assert.deepEqual([...root.noticeArgs], line ? [line] : []);
    assert.equal(area.text, value);
  }
  root.save(); area.text = 'changed'; reject({code:'invalid_argument'});
  assert.equal(root.statusNotice, 'form.failed', 'Cannot attach a stale line to a different draft');
  root.save(); reject({code:'conflict'}); assert.equal(root.statusNotice, 'error.conflict');
}
{
  const area = input('UNSAVED DRAFT'); let done, fail;
  const root = load('ui/RulesView.qml', {...base(), importExportFormat: 'json', service: {
    exportRules(format, ok, error) {done = ok; fail = error;}
  }}, {rulesTextEdit: area});
  root.exportText(); assert.equal(root.pending, true); done('{"rules":[]}');
  assert.equal(area.text, 'UNSAVED DRAFT'); assert.equal(root.exportedText, '{"rules":[]}'); assert.equal(root.statusNotice, 'rules.exportReady');
  root.exportText(); fail({code: 'transport_error'}); assert.equal(root.exportedText, ''); assert.equal(root.statusNotice, 'form.failed');
}
console.log('PASS: production form handlers validate, retain drafts on failure, prevent duplicate submission, clear on success/cancel, and preserve exported drafts/CIDRs');
for(const [value,expected] of [['https://example.invalid:8443/sub?fixture=yes','example.invalid'],
  ['https://opaque-fixture-token@example.invalid/sub','example.invalid'],
  ['https://fixture-user:fixture-password@example.invalid/sub','example.invalid'],
  ['https://[2001:db8::1]:8443/sub','2001:db8::1']]) {
  const name=input(''),url=input(value);let label;
  const root=load('ui/SubscriptionsView.qml',{...base(),service:{addSubscription(n) {label=n;}}},
    {subNameInput:name,subUrlInput:url,addToggle:input('')});
  root.submit();assert.equal(label,expected,'Default name is a host, never userinfo, query or port');
}
console.log('PASS: optional subscription names strip URL userinfo and preserve IPv6 hosts');

{
  const manual = input('ExactCaseApp');let done, sends=0;
  const root = load('ui/AppsView.qml',{...base(),configuredApps:[],routingAppsMode:'include',service:{
    setApps(mode,names,ok) {sends++;done=ok;assert.equal(mode,'include');assert.deepEqual(Array.from(names),['ExactCaseApp']);}
  }},{customAppInput:manual});
  const source=fs.readFileSync(path.join(__dirname,'../ui/AppsView.qml'),'utf8');
  const accepted=new Function('root','customAppInput','text','clear',source.match(/^        onAccepted: (.+)$/m)[1]);
  const submit=()=>accepted(root,manual,manual.text,manual.clear.bind(manual));
  submit();assert.equal(manual.text,'ExactCaseApp','Manual app draft must remain until backend success');
  // Rejection never calls success; keep the exact name available for a retry.
  assert.equal(manual.text,'ExactCaseApp');
  submit();assert.equal(sends,2);assert.equal(typeof done,'function');done();assert.equal(manual.text,'');
  root.configuredApps=['ExactCaseApp'];manual.text='ExactCaseApp';submit();
  manual.text='exactcaseapp';submit();
  manual.text='x'.repeat(257);submit();
  assert.equal(manual.text.length,257,'Overlong entries stay editable');
  manual.text='ExactCaseApp';submit();
  assert.equal(sends,2,'An already configured name does not resend');assert.equal(manual.text,'');
}
console.log('PASS: actual manual-app input handler retains the exact draft until acknowledgement and supports retry');
