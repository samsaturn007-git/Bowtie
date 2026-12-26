const { chromium, firefox } = require("playwright");
const assert = require("node:assert/strict");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const fs = require("node:fs");

async function exercise(engine) {
  const browser = await engine.launch({
    executablePath: process.env[engine.name().toUpperCase() + "_BIN"],
  });
  try {
    const page = await browser.newPage({
      viewport: { width: 1280, height: 870 },
      reducedMotion: "reduce",
    });
    page.setDefaultTimeout(6000);
    const errors = [];
    page.on("pageerror", (err) => errors.push(err.message));
    page.on("request", (req) => {
      if (req.url().startsWith("http")) errors.push(req.url());
    });
    await page.goto(pathToFileURL(path.resolve(process.argv[2] || "docs/index.html")).href);
    const windows = () => page.locator(".window").count();
    assert.equal(await windows(), 6);
    assert.equal(
      await page.locator(".selected.window").getAttribute("data-id"),
      "1",
    );
    await page.screenshot({
      path: ".build/browser-" + engine.name() + ".png",
      fullPage: true,
    });
    for (const [name, n] of Object.entries({
      Duo: 6,
      Trio: 6,
      "Left stack": 5,
      "Right stack": 5,
      Quad: 4,
      Five: 4,
      Six: 3,
      Strip: 6,
    })) {
      await page.getByRole("button", { name, exact: true }).click();
      assert.equal(await page.locator(".column").count(), n);
      assert.equal(await windows(), 6);
    }
    await page.click("#reset");
    await page.locator('[data-id="1"]').dragTo(page.locator('[data-id="0"]'));
    assert.equal(await page.locator(".column").count(), 5);
    await page.click("#tabs");
    assert.equal(await windows(), 5);
    await page.getByRole("button", { name: "Files", exact: true }).click();
    assert.equal(
      await page.locator(".selected.window").getAttribute("data-id"),
      "0",
    );
    await page.click("#unstack");
    assert.equal(await windows(), 6);
    await page.click("#undo");
    assert.equal(await windows(), 5);
    await page.click("#redo");
    assert.equal(await windows(), 6);
    await page.click("#stack");
    await page.locator("#width").fill("63");
    await page.click("#match");
    assert.equal(await page.locator("#ratio").textContent(), "63%");
    await page.fill("#save input", "Reading <test>");
    await page.click("#save button");
    await page.reload();
    await page.click("#saved button:first-child");
    assert.equal(await page.locator("#ratio").textContent(), "63%");
    const [download] = await Promise.all([
      page.waitForEvent("download"),
      page.click("#export"),
    ]);
    const layout = JSON.parse(fs.readFileSync(await download.path(), "utf8"));
    assert.equal(
      layout.columns.reduce((n, c) => n + c.count, 0),
      6,
    );
    assert(layout.columns.every((c) => c.percent === 63));
    await page.click("#saved button:last-child");
    await page.keyboard.press("ArrowRight");
    assert.match(await page.textContent("#position"), /Column 2/);
    for (const width of [320, 390, 768, 960]) {
      await page.setViewportSize({ width, height: 740 });
      assert(
        await page.evaluate(
          () => document.documentElement.scrollWidth <= innerWidth,
        ),
        "Overflow at " + width,
      );
      if (width === 390)
        await page.screenshot({
          path: ".build/mobile-" + engine.name() + ".png",
          fullPage: true,
        });
    }
    assert.deepEqual(errors, []);
    console.log(
      engine.name() +
        ": presets, drag, tabs, undo, widths, saved workspaces, export, keyboard, responsive sizes and offline loading passed",
    );
  } finally {
    await browser.close();
  }
}
(async () => {
  for (const engine of [chromium, firefox]) await exercise(engine);
})().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
