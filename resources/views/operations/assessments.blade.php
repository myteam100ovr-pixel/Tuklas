<x-app-layout><div class="trainer-courses suite-page operations-page">
    <x-workspace-heading eyebrow="TESDA · ASSESSMENTS" title="{{ __('Assessment records') }}" description="Authorized staff record schedules and results for accepted trainees." />
    @if (session('status'))<p role="status">{{ session('status') }}</p>@endif @if ($errors->any())<p role="alert">{{ $errors->first() }}</p>@endif
    @if (auth()->user()->hasRole(\App\Enums\Role::Admin, \App\Enums\Role::TesdaAdmin))<section class="operations-card"><h2>{{ __('Add assessment') }}</h2><form method="POST" action="{{ route('assessments.store') }}">@csrf
        <label>{{ __('Trainee') }} <select name="training_application_id" required>@foreach ($eligibleApplications as $application)<option value="{{ $application->id }}">{{ $application->user->name }} — {{ $application->program->title }}</option>@endforeach</select></label>
        <label>{{ __('Scheduled at') }} <x-ui.datetime-picker name="scheduled_at" :value="old('scheduled_at')" /></label><label>{{ __('Status') }} <select name="status"><option value="scheduled">Scheduled</option><option value="completed">Completed</option><option value="cancelled">Cancelled</option></select></label>
        <label>{{ __('Result') }} <select name="result"><option value="">{{ __('Pending') }}</option><option value="passed">Passed</option><option value="failed">Failed</option></select></label><label>{{ __('Notes') }} <textarea name="notes"></textarea></label><button type="submit">{{ __('Save assessment') }}</button>
    </form></section>@endif
    @forelse ($records as $record)<article class="operations-card"><h2>{{ $record->application->program->title }} <span class="operations-status">{{ \Illuminate\Support\Str::headline($record->status) }}</span></h2><p>{{ $record->application->user->name }} · {{ $record->application->session?->center?->name }}</p><p>{{ $record->scheduled_at?->format('M j, Y g:i A') }} · Result: {{ $record->result ? \Illuminate\Support\Str::headline($record->result) : 'Pending' }}</p><p>{{ $record->notes }}</p>
        @if (auth()->user()->hasRole(\App\Enums\Role::Admin, \App\Enums\Role::TesdaAdmin))<details><summary>{{ __('Update record') }}</summary><form method="POST" action="{{ route('assessments.update', $record) }}">@csrf @method('PUT')
            <input type="hidden" name="training_application_id" value="{{ $record->training_application_id }}"><label>{{ __('Scheduled at') }} <x-ui.datetime-picker name="scheduled_at" :value="old('scheduled_at', $record->scheduled_at?->format('Y-m-d\TH:i'))" /></label>
            <label>{{ __('Status') }} <select name="status">@foreach (['scheduled', 'completed', 'cancelled'] as $status)<option value="{{ $status }}" @selected($record->status === $status)>{{ \Illuminate\Support\Str::headline($status) }}</option>@endforeach</select></label>
            <label>{{ __('Result') }} <select name="result"><option value="">{{ __('Pending') }}</option><option value="passed" @selected($record->result === 'passed')>Passed</option><option value="failed" @selected($record->result === 'failed')>Failed</option></select></label><label>{{ __('Notes') }} <textarea name="notes">{{ $record->notes }}</textarea></label><button type="submit">{{ __('Update') }}</button>
        </form></details>
            <form method="POST" action="{{ route('assessments.destroy', $record) }}" onsubmit="return confirm('Permanently delete this assessment record?')">
                @csrf
                @method('DELETE')
                <button class="operations-secondary" type="submit">{{ __('Delete assessment record') }}</button>
            </form>
        @endif
    </article>@empty <p class="operations-empty">{{ __('No assessments recorded yet.') }}</p> @endforelse
    {{ $records->links() }}
</div></x-app-layout>
