@props(['name', 'value' => null])

@php
    $value = $value instanceof \DateTimeInterface ? $value->format('Y-m-d') : $value;
@endphp

<input {{ $attributes->merge(['type' => 'date', 'name' => $name, 'value' => $value]) }}>
