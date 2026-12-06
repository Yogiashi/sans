import { expect, test } from "@playwright/test";

test("トップページが表示される", async ({ page }) => {
  await page.goto("/");

  await expect(page.getByRole("heading", { name: "sans" })).toBeVisible();
});

test("ホーム画面に追加するためのマニフェストとアイコンが読み込める", async ({
  page,
  request,
}) => {
  await page.goto("/");
  const manifestHref = await page
    .locator('link[rel="manifest"]')
    .getAttribute("href");
  const appleIconHref = await page
    .locator('link[rel="apple-touch-icon"]')
    .getAttribute("href");
  expect(manifestHref).not.toBeNull();
  expect(appleIconHref).not.toBeNull();

  const manifestResponse = await request.get(manifestHref!);
  expect(manifestResponse.ok()).toBe(true);
  const manifest = (await manifestResponse.json()) as {
    name: string;
    display: string;
    icons: { src: string; sizes: string }[];
  };
  expect(manifest.name).toBe("sans");
  expect(manifest.display).toBe("standalone");
  // Chrome がインストールに求める大きさ
  expect(manifest.icons.map((icon) => icon.sizes)).toEqual(
    expect.arrayContaining(["192x192", "512x512"]),
  );

  for (const src of [
    ...manifest.icons.map((icon) => icon.src),
    appleIconHref!,
  ]) {
    const response = await request.get(src);
    expect(response.ok(), src).toBe(true);
    expect(response.headers()["content-type"], src).toBe("image/png");
  }
});
