@props(['name', 'title', 'trigger', 'maxWidth' => '42rem'])

<div {{ $attributes->class(['ui-modal']) }} x-data="{ open: false }" x-on:open-modal.window="if ($event.detail === '{{ $name }}') open = true" x-on:close-modal.window="if ($event.detail === '{{ $name }}') open = false" x-on:keydown.escape.window="open = false">
    <button type="button" class="ui-modal__trigger" x-on:click="open = true">{{ $trigger }}</button>
    <template x-teleport="body">
        <div x-cloak x-show="open" class="ui-modal__backdrop" x-on:click.self="open = false" role="presentation">
            <section class="ui-modal__dialog" role="dialog" aria-modal="true" aria-labelledby="{{ $name }}-title" style="--ui-modal-width: {{ $maxWidth }}" x-trap.inert.noscroll="open">
                <header class="ui-modal__header">
                    <h2 id="{{ $name }}-title">{{ $title }}</h2>
                    <button type="button" class="ui-modal__close" aria-label="{{ __('Close dialog') }}" x-on:click="open = false">&times;</button>
                </header>
                <div class="ui-modal__content">{{ $slot }}</div>
            </section>
        </div>
    </template>
</div>
