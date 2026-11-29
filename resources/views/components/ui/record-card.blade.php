@props(['title', 'status' => null, 'statusTone' => 'neutral'])

<article {{ $attributes->class(['ui-record-card']) }}>
    <header class="ui-record-card__header">
        <h2>{{ $title }}</h2>
        @if ($status)
            <span class="ui-record-card__status ui-record-card__status--{{ $statusTone }}">{{ $status }}</span>
        @endif
    </header>
    <div class="ui-record-card__body">{{ $slot }}</div>
    @if (isset($actions))
        <footer class="ui-record-card__actions">{{ $actions }}</footer>
    @endif
</article>
