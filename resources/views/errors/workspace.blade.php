@php
    $status = $exception->getStatusCode();
    [$heading, $message] = match ($status) {
        403 => ['Access unavailable', 'Your account does not have access to this page. If your account was disabled, contact your administrator.'],
        404 => ['Page not found', 'This page may have moved or is no longer available.'],
        419 => ['Your session expired', 'Reload the page and sign in again before submitting. Your last submission may not have been saved.'],
        429 => ['A little too many requests', 'Please wait a moment before trying again.'],
        default => ['Something went wrong', 'We could not complete this request. Please try again shortly.'],
    };
@endphp
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ $heading }} · Tuklas</title>
    <style>
        * { box-sizing: border-box; } body { margin:0; min-height:100vh; display:grid; place-items:center; padding:clamp(16px,4vw,32px); background:#0d0c11; color:#f8f7fb; font:16px/1.65 'DM Sans',system-ui,sans-serif; } main { width:100%; max-width:680px; padding:clamp(24px,5vw,48px); background:#16151d; border:1px solid #262433; border-radius:18px; } small { color:#a78bfa; letter-spacing:.12em; font-size:.7rem; } h1 { margin:.9rem 0; font-size:clamp(28px,5vw,40px); line-height:1.15; letter-spacing:-.04em; } p { color:#d7d4e2; } a { display:inline-flex; align-items:center; justify-content:center; min-height:44px; margin-top:16px; padding:10px 18px; border-radius:9px; background:#7c3aed; color:white; font-weight:600; text-decoration:none; } a:hover { background:#6d28d9; } a:focus-visible { outline:3px solid #a78bfa; outline-offset:4px; }
    </style>
</head>
<body><main><small>TUKLAS / {{ $status }}</small><h1>{{ $heading }}</h1><p>{{ $message }}</p><a href="{{ route('home') }}">Return to home</a></main></body>
</html>
