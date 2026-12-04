<x-app-layout><div class="trainer-courses suite-page operations-page">
    <x-workspace-heading eyebrow="TESDA · CENTERS" title="Training centers" description="Manage PTC, PSAT, and private training providers and their course offerings." />
    @include('operations.search', ['placeholder' => 'Search centers or places', 'count' => $centers->total()])
    @if (session('status'))<p role="status">{{ session('status') }}</p>@endif @if ($errors->any())<p role="alert">{{ $errors->first() }}</p>@endif
    @if ($canManage)@php($creatingCenter = old('_operation') === 'create-center')<section class="operations-card"><h2>Add center</h2><form method="POST" action="{{ route('centers.store') }}">@csrf<input type="hidden" name="_operation" value="create-center">
        <label>{{ __('Name') }} <input name="name" required value="{{ $creatingCenter ? old('name') : '' }}"></label><label>Type <select name="type"><option value="PTC" @selected(! $creatingCenter || old('type') === 'PTC')>PTC · Provincial Training Center</option><option value="PSAT" @selected($creatingCenter && old('type') === 'PSAT')>PSAT · Pangasinan School of Arts and Trades</option><option value="PRIVATE" @selected($creatingCenter && old('type') === 'PRIVATE')>Private training center</option></select></label>
        <label>{{ __('Address') }} <input name="address" value="{{ $creatingCenter ? old('address') : '' }}"></label><label>{{ __('Email') }} <input type="email" name="contact_email" value="{{ $creatingCenter ? old('contact_email') : '' }}"></label><label>{{ __('Phone') }} <input name="contact_phone" value="{{ $creatingCenter ? old('contact_phone') : '' }}"></label>
        <label>{{ __('Status') }} <select name="is_active"><option value="1" @selected(! $creatingCenter || old('is_active') === '1')>{{ __('Active') }}</option><option value="0" @selected($creatingCenter && old('is_active') === '0')>{{ __('Inactive') }}</option></select></label><button type="submit">Save center</button>
    </form></section>@endif
    @forelse ($centers as $center)<article class="operations-card"><h2>{{ $center->name }} <span class="operations-status">{{ $center->type }}</span></h2><p>{{ $center->address }}</p><p>{{ $center->contact_email }} {{ $center->contact_phone }}</p>
        <section aria-label="{{ $center->name }} program offerings"><h3>Program offerings <span class="operations-status">{{ $center->programs->count() }}</span></h3>
            @forelse ($center->programs as $program)
                <p><strong>{{ $program->title }}</strong> · {{ $program->duration_days ? $program->duration_days.' training days' : 'Duration not specified' }} @if ($canManage)<span class="operations-status">{{ \Illuminate\Support\Str::headline($program->status) }}</span>@endif</p>
                @if ($canManage)
                    <details><summary>Edit course</summary>
                        @include('operations.center-program-form', ['center' => $center, 'program' => $program])
                    </details>
                    @if ($program->applications_count > 0 || $program->sessions_count > 0 || $program->teaching_assignments_count > 0)
                        <p class="operations-empty">This course has applications, schedules, or trainer assignments. Archive it instead of deleting it so those records are preserved.</p>
                    @else
                        <form method="POST" action="{{ route('centers.programs.destroy', [$center, $program]) }}">
                            @csrf
                            @method('DELETE')
                            <button class="operations-secondary" type="submit">Delete course</button>
                        </form>
                    @endif
                @endif
            @empty<p class="operations-empty">{{ $canManage ? 'No program offerings loaded for this center yet.' : 'No published offerings listed yet.' }}</p>@endforelse
        </section>
        @if ($canManage)
            <details><summary>Add a course to this center</summary>
                @include('operations.center-program-form', ['center' => $center, 'program' => $newProgram])
            </details>
        @endif
        @if ($canManage)<details><summary>Edit center</summary><form method="POST" action="{{ route('centers.update', $center) }}">@csrf @method('PUT')
            <label>{{ __('Name') }} <input name="name" required value="{{ $center->name }}"></label><label>Type <select name="type"><option value="PTC" @selected($center->type === 'PTC')>PTC · Provincial Training Center</option><option value="PSAT" @selected($center->type === 'PSAT')>PSAT · Pangasinan School of Arts and Trades</option><option value="PRIVATE" @selected($center->type === 'PRIVATE')>Private training center</option></select></label>
            <label>{{ __('Address') }} <input name="address" value="{{ $center->address }}"></label><label>{{ __('Email') }} <input type="email" name="contact_email" value="{{ $center->contact_email }}"></label><label>{{ __('Phone') }} <input name="contact_phone" value="{{ $center->contact_phone }}"></label>
            <label>{{ __('Status') }} <select name="is_active"><option value="1" @selected($center->is_active)>{{ __('Active') }}</option><option value="0" @selected(! $center->is_active)>{{ __('Inactive') }}</option></select></label><button type="submit">{{ __('Update') }}</button>
        </form></details>
            <p>Centers with linked accounts, programs, sessions, or scholarships can’t be deleted. Deactivate them to preserve those records.</p>
            <form method="POST" action="{{ route('centers.destroy', $center) }}" onsubmit="return confirm('Delete this training center? This action cannot be undone.')">
                @csrf
                @method('DELETE')
                <button class="operations-secondary" type="submit">Delete center</button>
            </form>
        @endif
    </article>@empty <p class="operations-empty">{{ request()->filled('q') ? 'No centers match your search.' : 'No training centers yet.' }}</p> @endforelse
    {{ $centers->links() }}
</div></x-app-layout>
