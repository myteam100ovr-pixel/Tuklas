@props(['tabs' => [], 'label' => __('Section navigation')])

<nav {{ $attributes->class(['tk-admin-page-tabs']) }} aria-label="{{ $label }}">
    @foreach ($tabs as $tab)
        <a class="tk-admin-page-tab {{ $tab['active'] ? 'is-active' : '' }}" href="{{ $tab['href'] }}" @if ($tab['active']) aria-current="page" @endif>
            {{ __($tab['label']) }}
        </a>
    @endforeach
</nav>
