// node testdata/household.cjs <v2.2.0 image> <absolute Linux Go binary path>
const { execFileSync } = require('node:child_process');
const { randomUUID } = require('node:crypto');
const { setTimeout: delay } = require('node:timers/promises');
const [image, binary] = process.argv.slice(2);
if (!image || !require('node:fs').statSync(binary).isFile()) throw Error('Image and test binary required');
const name = 'household-' + randomUUID();
const docker = (...args) => execFileSync('docker', args, { encoding: 'utf8' }).trim();
const secret = randomUUID();
const ownerPassword = randomUUID(),
    memberPassword = randomUUID();
let host,
    running = false;

async function start(upgrade, members = '') {
    docker(
        'run',
        '-d',
        '--name',
        name,
        '-v',
        name + ':/ezbookkeeping/data',
        '-p',
        '127.0.0.1::8080',
        '-e',
        'EBK_SECURITY_SECRET_KEY=' + secret,
        '-e',
        'EBK_USER_ENABLE_REGISTER=false',
        '-e',
        'EBK_HOUSEHOLD=' + members,
        ...(upgrade ? ['-v', binary + ':/ezbookkeeping/ezbookkeeping:ro'] : []),
        image,
    );
    running = true;
    host = 'http://' + docker('port', name, '8080/tcp') + '/api/';
    for (let i = 0; i < 50; i++) {
        if (
            await fetch(host + '../')
                .then((r) => r.ok)
                .catch(() => false)
        )
            return;
        await delay(250);
    }
    throw Error('Test container failed to start');
}

function stop() {
    if (!running) return;
    docker('stop', name);
    docker('rm', name);
    running = false;
}

async function api(token, path, data) {
    const res = await fetch(host + (token ? 'v1/' : '') + path, {
        headers: {
            'X-Timezone-Offset': '0',
            'Content-Type': 'application/json',
            ...(token ? { Authorization: 'Bearer ' + token } : {}),
        },
        method: data ? 'POST' : 'GET',
        body: JSON.stringify(data),
    });
    const obj = await res.json();
    if (!obj.success) throw Error(path + ' ' + obj.errorMessage + ' ' + obj.errorCode);
    return obj.result;
}
const login = async (loginName) =>
    (
        await api(null, 'authorize.json', {
            loginName,
            password: loginName === 'memberx' ? memberPassword : ownerPassword,
        })
    ).token;
const account = (name) => ({
    name,
    category: 1,
    type: 1,
    icon: '1',
    color: 'abcdef',
    currency: 'CNY',
    balance: '1000',
    balanceTime: Math.floor(Date.now() / 1000) - 3600,
});
const assert = require('node:assert/strict');

async function run() {
    docker('volume', 'create', name);
    await start(false);
    const ids = [];
    for (const user of ['ownerx', 'memberx', 'otherx']) {
        const output = docker(
            'exec',
            name,
            './ezbookkeeping',
            '--no-boot-log',
            'userdata',
            'user-add',
            '--username',
            user,
            '--nickname',
            user,
            '--email',
            user + '@example.com',
            '--default-currency',
            'CNY',
            '--password',
            user === 'memberx' ? memberPassword : ownerPassword,
        );
        ids.push(output.match(/\[Uid\]\s+(\d+)/)[1]);
        await delay(1100); // Separate CLI processes generate time-based IDs.
    }
    await api(await login('ownerx'), 'accounts/add.json', account('Legacy'));
    stop();
    await start(true, ids[0] + ':Alex,' + ids[1] + ':Sam');
    const o = await login('ownerx'),
        m = await login('memberx'),
        x = await login('otherx');
    assert.deepEqual(await api(x, 'accounts/list.json'), []);
    const legacy = (await api(o, 'accounts/list.json'))[0];
    const suffix = Date.now().toString().slice(-6);
    const cat = async (type, parentId = '0') =>
        api(m, 'transaction/categories/add.json', {
            name: 'test' + type + suffix + parentId.slice(-3),
            icon: '1',
            color: 'abcdef',
            parentId,
            type,
        });
    const category = await cat(2, (await cat(2)).id);
    const body = {
        time: Math.floor(Date.now() / 1000) - 60,
        utcOffset: 0,
        sourceAccountId: legacy.id,
        categoryId: category.id,
        sourceAmount: 125,
        type: 3,
        comment: 'sample',
        createdBy: '123',
        creatorLabel: 'Fake',
    };
    const tx = await api(m, 'transactions/add.json', body);

    assert.equal(tx.creatorLabel, 'Sam');
    const get = 'transactions/get.json?id=' + tx.id;
    assert.equal((await api(o, get)).creatorLabel, 'Sam');
    await assert.rejects(api(x, get));
    await assert.rejects(api(x, 'transactions/add.json', body));
    const update = { ...body, id: tx.id, comment: 'changed', sourceAmount: 130 };
    assert.equal((await api(o, 'transactions/modify.json', update)).creatorLabel, 'Sam');
    assert.equal((await api(m, get)).creatorLabel, 'Sam');
    console.log('shared edit & outsider denial OK');
    const other = await api(m, 'accounts/add.json', account('Wallet' + suffix));
    assert.ok((await api(o, 'accounts/list.json')).some((a) => a.id === other.id));
    const transferCat = await cat(3, (await cat(3)).id);
    const transfer = await api(o, 'transactions/add.json', {
        ...body,
        type: 4,
        categoryId: transferCat.id,
        destinationAccountId: other.id,
        destinationAmount: 125,
    });
    assert.equal(transfer.creatorLabel, 'Alex');
    assert.equal((await api(m, 'transactions/get.json?id=' + transfer.id)).creatorLabel, 'Alex');
    await assert.rejects(api(x, 'transactions/delete.json', { id: transfer.id }));
    await api(m, 'transactions/delete.json', { id: transfer.id });
    await assert.rejects(api(o, 'transactions/get.json?id=' + transfer.id));
    const d = new Date();
    const list = await api(
        m,
        'transactions/list/by_month.json?year=' + d.getUTCFullYear() + '&month=' + (d.getUTCMonth() + 1),
    );
    assert.ok(list.items.some((entry) => entry.id === tx.id && entry.creatorLabel === 'Sam'));
    await assert.rejects(api(m, 'transactions/batch_delete.json', { ids: [tx.id], password: ownerPassword }));
    await api(m, 'transactions/batch_delete.json', { ids: [tx.id], password: memberPassword });
    await assert.rejects(api(o, get));
    assert.equal(
        (await api(m, 'accounts/list.json')).find((a) => a.id === legacy.id).balance,
        legacy.balance,
    );
    assert.equal((await api(m, 'users/profile/get.json')).username, 'memberx');
    await assert.rejects(api(m, 'data/clear/all.json', {}));
    console.log('transfer, delete, balance, personal identity and bulk clear checks passed');
    const tag = await api(m, 'transaction/tags/add.json', { name: 'Tag' + suffix });
    const path = 'transaction/tags/get.json?id=' + tag.id;
    assert.equal((await api(o, path)).name, tag.name);
    await assert.rejects(api(x, path));
    await api(o, 'transaction/tags/modify.json', { id: tag.id, name: 'Another' + suffix });
    await api(m, 'transaction/tags/delete.json', { id: tag.id });
    for (const endpoint of [
        'transaction/categories/list',
        'transaction/tags/groups/list',
        'transaction/tags/list',
        'transactions/count',
        'transactions/list?count=30',
        'data/statistics',
    ]) {
        const route = endpoint.replace('?', '.json?') + (endpoint.includes('?') ? '' : '.json');
        assert.deepEqual(await api(o, route), await api(m, route));
    }
    for (const path of ['transactions', 'transactions/by_account'])
        await assert.rejects(api(m, 'data/clear/' + path + '.json', {}));
    console.log('tag CRUD, totals, lists and destructive operations OK');
    stop();
    await start(true);
    assert.deepEqual(await api(m, 'accounts/list.json'), []);
    assert.ok((await api(o, 'accounts/list.json')).length > 0);
    console.log('Revocation with existing tokens passed');
}

run().finally(() => {
    stop();
    docker('volume', 'rm', name);
});
