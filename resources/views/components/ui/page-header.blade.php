@props(['eyebrow', 'title', 'subtitle' => null])

<header {{ $attributes->class(['suite-heading']) }}>
    <div>
        <p class="workspace-eyebrow">{{ $eyebrow }}</p>
        <h1>{{ $title }}<span>.</span></h1>
        @if ($subtitle)
            <p class="suite-description">{{ $subtitle }}</p>
        @endif
    </div>
    @if (isset($actions))
        <div class="suite-heading-actions">{{ $actions }}</div>
    @endif
</header>
