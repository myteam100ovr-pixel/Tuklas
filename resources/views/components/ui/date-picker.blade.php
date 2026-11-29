<div>
    <!-- Do what you can, with what you have, where you are. - Theodore Roosevelt -->
</div>
@props(['name', 'value' => null])

@php
    $value = $value instanceof \DateTimeInterface ? $value->format('Y-m-d') : $value;
@endphp

<input {{ $attributes->merge(['type' => 'date', 'name' => $name, 'value' => $value]) }}>