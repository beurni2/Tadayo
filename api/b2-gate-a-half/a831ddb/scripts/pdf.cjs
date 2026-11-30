// Prints an HTML file to a PDF with Playwright's Chromium: node pdf.cjs <html> <pdf>
const { chromium } = require("playwright");
const { pathToFileURL } = require("node:url");

(async () => {
  const [html, pdf] = process.argv.slice(2);
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage();
    await page.goto(pathToFileURL(html).href, { waitUntil: "load" });
    await page.pdf({
      path: pdf,
      format: "A4",
      landscape: true,
      printBackground: true,
      margin: { top: "14mm", bottom: "14mm", left: "12mm", right: "12mm" },
    });
  } finally {
    await browser.close();
  }
})().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
