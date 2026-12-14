@props([
    'municipality' => null,
    'barangay' => null,
    'wrapperClass' => 'field-row',
    'fieldClass' => 'field',
    'municipalityName' => 'municipality',
    'barangayName' => 'barangay',
    'required' => true,
    'inputClass' => 'input',
])

@php
    $storedBarangay = old($barangayName, $barangay);
    $storedMunicipality = old($municipalityName, $municipality);
@endphp

<div {{ $attributes->merge(['class' => $wrapperClass]) }} data-pangasinan-location
    data-stored-location="{{ $storedBarangay }}" data-stored-municipality="{{ $storedMunicipality }}">
    <label class="{{ $fieldClass }}">
        <span>{{ __('Municipality') }}</span>
        <select class="{{ $inputClass }}" name="{{ $municipalityName }}" @if ($required) required @endif autocomplete="address-level2" data-municipality-select>
            <option value="">{{ __('Choose municipality') }}</option>
            @foreach (config('pangasinan_locations') as $name => $barangays)
                <option value="{{ $name }}" data-barangays="{{ implode('|', $barangays) }}" @selected($storedMunicipality === $name)>{{ $name }}</option>
            @endforeach
        </select>
        @error($municipalityName)<small class="field-error">{{ $message }}</small>@enderror
    </label>
    <label class="{{ $fieldClass }}">
        <span>{{ __('Barangay') }}</span>
        <select class="{{ $inputClass }}" name="{{ $barangayName }}" @if ($required) required @endif autocomplete="address-level3" data-barangay-select>
            <option value="">{{ __('Choose municipality first') }}</option>
        </select>
        @error($barangayName)<small class="field-error">{{ $message }}</small>@enderror
    </label>
</div>
