@props(['action', 'method' => 'GET'])

<form {{ $attributes->class(['ui-filter-bar']) }} method="{{ strtoupper($method) }}" action="{{ $action }}">
    {{ $slot }}
</form>
