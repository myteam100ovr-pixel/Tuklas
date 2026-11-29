<div>
    <!-- Knowing is not enough; we must apply. Being willing is not enough; we must do. - Leonardo da Vinci -->
</div>
@props(['name', 'value' => null])

@php
    if ($value instanceof \DateTimeInterface) {
        $value = $value->format('Y-m-d\TH:i');
    } elseif (is_string($value)) {
        $value = preg_replace('/^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})(?::\d{2})?$/', '$1T$2', $value);
    }
@endphp

<input {{ $attributes->merge(['type' => 'datetime-local', 'name' => $name, 'value' => $value]) }}>