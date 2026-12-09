<?php
// Post a picture to one or more accounts, with its alt text.
//
// Usage: php post-with-picture.php WHEN PICTURE "ALT TEXT" "TEXT" ACCOUNT_ID [ACCOUNT_ID ...]
//
// WHEN is draft, next_free or a time such as 2026-11-27T09:00 (see create-post.php).
// PICTURE is a file on this computer (poster.png), uploaded with the request, or a
// public https address that Keep 'em Posted fetches. The alt text goes out with the
// post on the platforms that have alt text.
require __DIR__ . '/keepemposted.php';

[$when, $picture, $altText, $text] = array_pad(array_slice($argv, 1, 4), 4, null);
$accountIds = array_slice($argv, 5);
if (!$accountIds) {
    fwrite(STDERR, "Usage: php post-with-picture.php WHEN PICTURE \"ALT TEXT\" \"TEXT\" ACCOUNT_ID [ACCOUNT_ID ...]\n");
    exit(1);
}
if (!str_starts_with($picture, 'https://') && !is_file($picture)) {
    fwrite(STDERR, "No such file: $picture\n");
    exit(1);
}

kep_run(function () use ($when, $picture, $altText, $text, $accountIds) {
    $media = str_starts_with($picture, 'https://')
        ? kep_post('/media/from-url', ['url' => $picture, 'alt_text' => $altText])['media']
        : kep_upload($picture, $altText)['media'];
    echo "Picture {$media['id']}: {$media['width']} x {$media['height']}, " . intdiv($media['size_bytes'], 1024) . " kB\n";

    $body = [
        'text' => $text,
        'media_ids' => [$media['id']],
        'accounts' => array_map(fn ($id) => ['account_id' => $id], $accountIds),
    ];
    if ($when !== 'draft') {
        $body['schedule_at'] = $when;
    }
    kep_print_created(kep_post('/posts', $body, kep_new_idempotency_key()));
});
