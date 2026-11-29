@props(['pills' => [], 'label' => __('Filter records by status')])

<nav {{ $attributes->class(['ui-status-pills']) }} aria-label="{{ $label }}">
    @foreach ($pills as $pill)
        <a class="ui-status-pill {{ $pill['active'] ? 'is-active' : '' }}" href="{{ $pill['href'] }}" @if ($pill['active']) aria-current="page" @endif>
            <span>{{ __($pill['label']) }}</span>
            @if (array_key_exists('count', $pill))
                <span class="ui-status-pill__count">{{ $pill['count'] }}</span>
            @endif
        </a>
    @endforeach
</nav>
