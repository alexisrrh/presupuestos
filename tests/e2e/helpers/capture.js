/**
 * Store screenshots inside Playwright's per-test artifact directory.
 * This keeps evidence portable across Windows, CI and parallel runs.
 */
export function screenshotPath(testInfo, fileName) {
  return testInfo.outputPath('screenshots', fileName)
}

export async function captureScreenshot(page, testInfo, fileName) {
  await page.screenshot({ path: screenshotPath(testInfo, fileName), fullPage: true })
}
