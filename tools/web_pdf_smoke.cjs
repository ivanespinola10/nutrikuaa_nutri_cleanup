'use strict';
const {waitForStatus} = require('./web_policy.cjs');
// Separate full-browser smoke: keep the established backup/vault test intact.
// All records and PDF data below are synthetic QA fixtures, never patient data.
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const crypto = require('node:crypto');
const { execFileSync } = require('node:child_process');
const { chromium } = require('playwright');

const premium = process.argv.includes('--premium');
const origin = premium ? 'http://127.0.0.1:18764' : 'http://127.0.0.1:8080';
const password = 'synthetic-pdf-vault-9CD487';
const firstName = 'NUTRIQA_PDF_9CD487';
const lastName = 'SOLO PRUEBA';
const fullName = firstName + ' ' + lastName;
const timeout = 120000;

function button(page, name) {
  return page.getByRole('button', {name, exact: true});
}

function choice(page, name) {
  return page.getByRole('checkbox', {name, exact: true})
    .or(page.getByRole('radio', {name, exact: true}))
    .or(page.getByRole('button', {name, exact: true}))
    .or(page.getByText(name, {exact: true})).first();
}

async function fillVerified(page, name, value) {
  const input = page.getByRole('textbox', {name, exact: true});
  for (let attempt = 0; attempt < 3; attempt++) {
    await input.click({timeout: 45000});
    await page.waitForTimeout(350);
    await input.press('ControlOrMeta+a');
    await input.press('Backspace');
    await input.pressSequentially(value, {delay: 65});
    await page.waitForTimeout(350);
    if (await input.inputValue() === value) return;
  }
  throw Error('Incomplete synthetic input: ' + name);
}

async function navigate(page, name) {
  const nav = page.getByRole('tab', {name: new RegExp(name)})
    .or(page.getByRole('button', {name: new RegExp('^' + name + '\\b')}))
    .or(page.getByText(name, {exact: true})).first();
  await nav.click({timeout: 45000});
}

async function reveal(page, locator, label) {
  const until = Date.now() + 30000;
  while (Date.now() < until) {
    const box = await locator.boundingBox({timeout: 800}).catch(() => null);
    const viewport = page.viewportSize();
    if (box && box.y >= 100 && box.y + box.height <= viewport.height - 10) return;
    // Scroll the actual Flutter main pane, not an offscreen accessibility node.
    await page.mouse.move(viewport.width - 100, viewport.height - 200);
    await page.mouse.wheel(0, box && box.y < 100 ? -450 : 450);
    await page.waitForTimeout(300);
  }
  throw Error('Could not reveal ' + label);
}

(async () => {
  // Full Chromium's new headless mode supports its built-in PDF viewer;
  // the existing backup smoke continues to use the default headless shell.
  const browser = await chromium.launch({headless: true, channel: 'chromium'});
  let page;
  try {
    const context = await browser.newContext({viewport: {width: 1440, height: 1500}});
    const checkPolicy = await require('./web_policy.cjs')(context, origin);
    const external = [];
    context.on('request', req => {
      if (/^https?:/.test(req.url()) && !req.url().startsWith(origin + '/')) external.push(new URL(req.url()).origin);
    });
    page = await context.newPage();
    page.on('pageerror', e => console.error('Page error:', e.message));
    page.on('console', m => {
      if (m.type() === 'error' || m.text().startsWith('NUTRI_QA ')) console.log(m.text());
    });
    await page.goto(origin + '/', {waitUntil: 'load', timeout});
    await waitForStatus(page, 'offlineReady', true, 180000);
    assert(await page.evaluate(() => navigator.pdfViewerEnabled === true),
      'The full browser must support inline PDF viewing to exercise this gate');
    await context.setOffline(true);

    await fillVerified(page, 'Creá una contraseña', password);
    await fillVerified(page, 'Confirmá tu contraseña', password);
    await button(page, 'Comenzar gratis').click();
    await button(page, premium ? 'Probar Premium' : 'Empezar gratis').click({timeout: 45000});
    await button(page, 'Aceptar y continuar').click({timeout: 45000});

    await button(page, 'Omitir guía').click({timeout: 45000});
    await button(page, 'Sugerencias').click({timeout: 15000});
    await button(page, 'Abrir correo').waitFor({timeout: 15000});
    await button(page, 'Cerrar').click({timeout: 15000});
    await button(page, 'Guía').click({timeout: 15000});
    await button(page, 'Ir a pacientes').click({timeout: 15000});
    await button(page, 'Nuevo paciente').click({timeout: 45000});
    await fillVerified(page, 'Nombre', firstName);
    await fillVerified(page, 'Apellido', lastName);
    await button(page, 'Crear paciente').click({timeout: 45000});
    await button(page, 'Guardar ficha y objetivos').waitFor({timeout: 45000});
    await page.getByText(fullName, {exact: false}).first().waitFor({timeout: 45000});
    console.log('Synthetic PDF patient created offline');

    await navigate(page, 'Planificador');
    await button(page, 'Nueva semana').click({timeout: 45000});
    await button(page, 'Cancelar').click({timeout: 15000});
    await button(page, 'Nueva semana').click({timeout: 15000});
    await button(page, 'Crear semana').click({timeout: 15000});
    // Flutter exposes the card title and count as one accessible group.
    await page.getByRole('group', {name: /^Resumen semanal Días con comidas: 0 de 7$/})
      .waitFor({timeout: 45000});
    const source = page.getByRole('checkbox', {name: 'USDA completo', exact: true});
    await reveal(page, source, 'USDA completo');
    await source.click({timeout: 45000});
    await page.getByRole('checkbox', {name: 'USDA completo', exact: true, checked: true})
      .waitFor({timeout: 45000});
    const search = page.getByRole('textbox', {name: 'Buscar alimento', exact: true});
    await reveal(page, search, 'Buscar alimento');
    await fillVerified(page, 'Buscar alimento', 'banana');
    await button(page, 'Buscar').click({timeout: 45000});
    const choose = button(page, 'Elegir').first();
    // Catalog preparation and search use the bundled verified database.
    await choose.waitFor({timeout: 90000});
    await reveal(page, choose, 'food search result');
    await choose.click({timeout: 45000});
    const add = button(page, 'Agregar');
    await reveal(page, add, 'Agregar');
    await add.click({timeout: 45000});
    // The app uses its default quantity solely as synthetic test content.
    await page.mouse.move(1200, 500);
    await page.mouse.wheel(0, -5000);
    await page.waitForTimeout(400);
    await page.getByRole('group', {name: /^Resumen semanal Días con comidas: 1 de 7$/})
      .waitFor({timeout: 60000});
    console.log('Synthetic weekly plan with bundled catalog food created offline');

    // Restart completely while still offline. The persisted patient is the
    // only patient, and the saved plan is the only week in this synthetic vault.
    // The PDF checks below independently confirm the persisted food and grams.
    await page.reload({waitUntil: 'load', timeout});
    await fillVerified(page, 'Contraseña local', password);
    await button(page, 'Ingresar a mi espacio').click({timeout: 45000});
    await navigate(page, 'Planificador');
    await page.getByRole('group', {name: /^Resumen semanal Días con comidas: 1 de 7$/})
      .waitFor({timeout: 60000});
    console.log('Synthetic weekly plan recovered after offline restart');


    await button(page, 'Revisar y exportar').click({timeout: 45000});
    const generate = button(page, 'Generar vista previa PDF');
    if (premium) {
      const field = /^Pie del documento \(opcional\)(?:\s|$)/;
      await reveal(page, page.getByRole('textbox', {name: field, exact: true}), field);
      await fillVerified(page, field, 'NUTRIQA CONSULTORIO 4821');
      await reveal(page, generate, 'Generar PDF');
    }
    await generate.click({timeout: 45000});
    // Preserve the product's incomplete-plan warning. This is a synthetic
    // one-item fixture, not a plan to be used by a real patient.
    await button(page, 'Continuar a vista previa').click({timeout: 45000});
    const frame = page.locator('iframe[title="Vista previa del PDF"]');
    await frame.waitFor({state: 'attached', timeout: 90000});
    const src = await frame.getAttribute('src');
    assert(src && src.startsWith('blob:' + origin + '/'), 'PDF preview must use a same-origin local blob');
    const preview = await page.evaluate(async url => {
      const response = await fetch(url);
      const bytes = await response.arrayBuffer();
      const digest = await crypto.subtle.digest('SHA-256', bytes);
      return {
        type: response.headers.get('content-type'),
        size: bytes.byteLength,
        header: new TextDecoder().decode(bytes.slice(0, 5)),
        digest: Array.from(new Uint8Array(digest), byte => byte.toString(16).padStart(2, '0')).join(''),
      };
    }, src);
    assert.equal(preview.type, 'application/pdf');
    assert.equal(preview.header, '%PDF-');
    assert(preview.size > 1000, 'PDF is missing or empty');
    // Inspect the exact downloaded file independently, without ever printing
    // its contents or preserving the plaintext PDF as a CI artifact.
    const downloadButton = button(page, 'Descargar PDF');
    await reveal(page, downloadButton, 'Descargar PDF');
    const [download] = await Promise.all([
      page.waitForEvent('download', {timeout: 60000}),
      downloadButton.click(),
    ]);
    assert(download.suggestedFilename().startsWith('Nutrikuaa_Plan_') &&
      download.suggestedFilename().endsWith('.pdf'), 'Unexpected PDF filename');
    assert.equal(await download.failure(), null, 'PDF download failed');
    const path = await download.path();
    const bytes = await fs.readFile(path);
    assert.equal(crypto.createHash('sha256').update(bytes).digest('hex'), preview.digest,
      'The downloaded PDF differs from its local preview');
    const content = execFileSync('pdftotext', ['-layout', path, '-'], {encoding: 'utf8'})
      .normalize('NFKC').replace(/\s+/g, ' ');
    assert(content.includes(firstName) && content.includes(lastName), 'PDF is missing the synthetic patient');
    assert(/banana|pl[aá]tano/i.test(content), 'PDF is missing the selected food');
    assert(/150(?:[.,]0+)?\s*g/i.test(content), 'PDF is missing the selected quantity');
    if (premium) {
      assert(content.includes('NUTRIQA CONSULTORIO 4821'), 'Personalized footer missing');
      assert(!content.includes('Versión Gratuita'), 'Free footer still present');
      console.log('Premium offline PDF and custom footer verified');
    } else {
      assert(/Generado con Nutrikuaa Nutri\s*-\s*Versión Gratuita/i.test(content),
        'Missing free-edition PDF attribution');
      console.log('Free offline PDF and attribution verified');
    }

    const option = choice(page, 'Mostrar resumen nutricional diario');
    await reveal(page, option, 'Mostrar resumen nutricional diario');
    await option.click({timeout: 45000});
    await frame.waitFor({state: 'detached', timeout: 45000});
    assert(await page.evaluate(async url => {
      try { await fetch(url); return false; } catch (_) { return true; }
    }, src), 'Old PDF object URL was not revoked after preview invalidation');
    console.log('Local preview URL revoked after document options changed');
    if (premium) {
      await navigate(page, 'Pacientes');
      for (const name of ['DOS', 'TRES', 'CUATRO']) {
        const create = button(page, 'Crear paciente');
        for (let attempt = 0; attempt < 3; attempt++) {
          await button(page, 'Nuevo paciente').click();
          if (await create.waitFor({timeout: 3500}).then(() => true, () => false)) break;
        }
        await create.waitFor({timeout: 5000});
        await fillVerified(page, 'Nombre', name);
        await fillVerified(page, 'Apellido', lastName);
        await create.click();
        await button(page, 'Guardar ficha y objetivos').waitFor({timeout: 15000});
        await page.getByText(name + ' ' + lastName, {exact: false}).first().waitFor({timeout: 15000});
      }
      await page.reload({waitUntil: 'load'});
      await fillVerified(page, 'Contraseña local', password);
      await button(page, 'Ingresar a mi espacio').click();
      await navigate(page, 'Pacientes');
      for (const name of [firstName, 'DOS', 'TRES', 'CUATRO']) {
        await page.getByText(name + ' ' + lastName, {exact: false}).first().waitFor({timeout: 15000});
      }
      console.log('Premium four synthetic patients recovered offline');
    }
    assert.equal(external.length, 0, 'Unexpected external requests during PDF flow: ' + external.join(', '));
    checkPolicy(premium ? 3 : 2);
    await context.close();
  } catch (error) {
    if (page && !page.isClosed()) {
      const ui = await page.locator('body').ariaSnapshot().catch(() => 'unavailable');
      console.log('PDF UI state:', ui.replace(/^([ \t]*- textbox(?: "[^"]*")?):.*$/gm, '$1: [redacted]')
        .replaceAll(password, '[redacted]'));
      await page.screenshot({path: '/tmp/nutri-browser/pdf-smoke-failure.png'}).catch(() => {});
    }
    throw error;
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
