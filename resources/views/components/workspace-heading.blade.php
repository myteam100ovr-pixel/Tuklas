@props(['eyebrow', 'title', 'description'])

<x-ui.page-header :$eyebrow :$title :subtitle="$description" {{ $attributes }}>
    @isset($actions)
        <x-slot:actions>{{ $actions }}</x-slot:actions>
    @endisset
</x-ui.page-header>
