<!doctype html>
<html lang="ar" dir="rtl">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ $title }} · {{ $siteName }}</title>
    <meta name="description" content="{{ $description }}">
    <meta name="robots" content="noindex, follow">
    <meta property="og:site_name" content="{{ $siteName }}">
    <meta property="og:type" content="{{ $ogType }}">
    <meta property="og:title" content="{{ $title }}">
    <meta property="og:description" content="{{ $description }}">
    <meta property="og:url" content="{{ $canonicalUrl }}">
    @if ($image)
        <meta property="og:image" content="{{ $image }}">
        <meta name="twitter:card" content="summary_large_image">
        <meta name="twitter:image" content="{{ $image }}">
    @else
        <meta name="twitter:card" content="summary">
    @endif
    <meta name="twitter:title" content="{{ $title }}">
    <meta name="twitter:description" content="{{ $description }}">
    <link rel="canonical" href="{{ $targetUrl }}">
    <meta http-equiv="refresh" content="0;url={{ $targetUrl }}">
    <script>window.location.replace(@json($targetUrl));</script>
</head>
<body style="font-family:system-ui,sans-serif;text-align:center;padding:48px 16px;color:#182420">
    <p>جاري التحويل إلى <a href="{{ $targetUrl }}">{{ $title }}</a>…</p>
</body>
</html>
