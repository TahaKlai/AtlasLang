const { chromium } = require("playwright-core");
const assert = require("node:assert/strict");
(async () => {
  const browser = await chromium.launch({ channel: "chrome", headless: true });
  try {
    const p = await browser.newPage({ viewport: { width: 1360, height: 920 } });
    p.setDefaultTimeout(5000);
    const errors = [];
    p.on("pageerror", (e) => errors.push(e.message));
    await p.goto("http://127.0.0.1:50921/");
    await p.waitForSelector("#status.online");
    await p.click("#step");
    await p.waitForSelector("#seek:enabled");
    const seek = async (i) =>
      p.locator("#seek").evaluate((n, i) => {
        n.value = i;
        n.dispatchEvent(new Event("input"));
      }, i);
    await seek(44);
    await p.screenshot({ path: "docs/desktop.png", fullPage: true });
    await p.click("#run");
    await p.click("#pause");
    const a = await p.inputValue("#seek");
    await p.waitForTimeout(240);
    assert.equal(await p.inputValue("#seek"), a);
    await p.keyboard.press("F10");
    assert.equal(+(await p.inputValue("#seek")), +a + 1);
    await p.selectOption("#speed", "0");
    await p.keyboard.press("Control+Enter");
    assert.equal(await p.textContent("#out"), "5\n");
    await p.click("text=Tokens");
    await p.waitForSelector("#listing .row");
    await p.click("text=AST");
    await p.waitForSelector("details");
    await p.click("text=Bytecode");
    await p.fill(
      "#src",
      (await p.inputValue("#src")).replace("fib(5)", "fib(true)"),
    );
    await p.waitForSelector(".bad mark");
    assert.match(await p.textContent("#out"), /Expected int, got bool/);
    await p.click("#reset");
    await p.waitForSelector("#listing .active");
    await p.setViewportSize({ width: 390, height: 844 });
    await p.click("#run");
    await p.waitForSelector("#out.value");
    assert(
      await p.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth,
      ),
    );
    await p.screenshot({ path: "docs/mobile.png", fullPage: true });
    for (const [name, expected] of Object.entries({
      scope: "inner\nouter\n",
      factorial: "720\n",
      logic: "false\n",
      fib: "55\n",
    })) {
      await p.selectOption("#example", name);
      await p.click("#run");
      await p.waitForSelector("#out.value");
      assert.equal(await p.textContent("#out"), expected);
    }
    assert.deepEqual(errors, []);
    console.log("Desktop and mobile passed");
  } finally {
    await browser.close();
  }
})().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
