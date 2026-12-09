// Post a picture to one or more accounts, with its alt text.
//
// Usage: node post-with-picture.mjs WHEN PICTURE "ALT TEXT" "TEXT" ACCOUNT_ID [ACCOUNT_ID ...]
//
// WHEN is draft, next_free or a time such as 2026-11-27T09:00 (see create-post.mjs).
// PICTURE is a file on this computer (poster.png), uploaded with the request, or a
// public https address that Keep 'em Posted fetches. The alt text goes out with the
// post on the platforms that have alt text.
import { existsSync } from "node:fs";
import { newIdempotencyKey, post, printCreated, run, upload } from "./keepemposted.mjs";

const [when, picture, altText, text, ...accountIds] = process.argv.slice(2);
if (!accountIds.length) {
  console.error('Usage: node post-with-picture.mjs WHEN PICTURE "ALT TEXT" "TEXT" ACCOUNT_ID [ACCOUNT_ID ...]');
  process.exit(1);
}
if (!picture.startsWith("https://") && !existsSync(picture)) {
  console.error(`No such file: ${picture}`);
  process.exit(1);
}

await run(async () => {
  const { media } = picture.startsWith("https://")
    ? await post("/media/from-url", { url: picture, alt_text: altText })
    : await upload(picture, altText);
  console.log(`Picture ${media.id}: ${media.width} x ${media.height}, ${Math.floor(media.size_bytes / 1024)} kB`);

  const body = { text, media_ids: [media.id], accounts: accountIds.map((id) => ({ account_id: id })) };
  if (when !== "draft") body.schedule_at = when;
  printCreated(await post("/posts", body, newIdempotencyKey()));
});
