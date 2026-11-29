<?php

namespace Tests\Feature;

use App\Enums\Role;
use App\Models\AssessmentRecord;
use App\Models\TrainingApplication;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AssessmentRecordControllerTest extends TestCase
{
    use RefreshDatabase;

    public function test_assessment_form_timestamp_with_seconds_is_saved(): void
    {
        $admin = User::factory()->create(['role' => Role::Admin, 'is_active' => true]);
        $application = TrainingApplication::factory()->create(['status' => 'accepted']);
        $scheduledAt = '2026-11-29 09:02:00';

        $this->actingAs($admin)
            ->from(route('assessments.index'))
            ->post(route('assessments.store'), [
                'training_application_id' => $application->id,
                'scheduled_at' => $scheduledAt,
                'status' => 'scheduled',
            ])
            ->assertRedirect(route('assessments.index'))
            ->assertSessionHas('status', 'Assessment recorded.');

        $assessment = AssessmentRecord::query()->sole();

        $this->assertModelExists($assessment);
        $this->assertSame($scheduledAt, $assessment->scheduled_at->format('Y-m-d H:i:s'));
    }
}
