<?php

namespace Tests\Feature;

use App\Enums\Role;
use App\Models\DocumentScan;
use App\Models\TrainingCenter;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class RoleNavigationTest extends TestCase
{
    use RefreshDatabase;

    public function test_removed_roles_are_not_available_for_new_accounts(): void
    {
        $admin = User::factory()->create(['role' => Role::Admin, 'is_active' => true]);

        $this->assertNull(Role::tryFrom('trainer'));
        $this->assertNull(Role::tryFrom('center_representative'));
        $this->assertSame(['admin', 'tesda_admin', 'youth'], array_map(fn (Role $role): string => $role->value, Role::cases()));

        foreach (['trainer', 'center_representative'] as $role) {
            $this->actingAs($admin)->post(route('admin.users.store'), [
                'first_name' => 'Old',
                'last_name' => 'Role',
                'email' => $role.'@example.test',
                'role' => $role,
                'is_active' => 1,
                'password' => 'StrongPassword123!',
                'password_confirmation' => 'StrongPassword123!',
            ])->assertSessionHasErrors('role');
        }
    }

    public static function workspaceRoles(): array
    {
        return [
            'PESO administrator' => [Role::Admin, 'admin.dashboard', true],
            'TESDA administrator' => [Role::TesdaAdmin, 'trainer.dashboard', false],
            'youth' => [Role::Youth, 'youth.dashboard', false],
        ];
    }

    #[DataProvider('workspaceRoles')]
    public function test_only_career_seekers_and_peso_admins_have_scanner_navigation(
        Role $role,
        string $dashboardRoute,
        bool $isPESOAdmin
    ): void {
        $user = User::factory()->create();
        $user->role = $role;
        $user->is_active = true;
        $user->email_verified_at = now();
        $user->save();
        if ($role === Role::Youth) {
            $this->completeAssessment($user);
        }

        $response = $this->actingAs($user)
            ->get(route($dashboardRoute))
            ->assertOk()
            ->assertSee('tk-tabs--workspace')
            ->assertSee('tk-account-identity', false)
            ->assertSee('tk-account-role', false)
            ->assertSee($user->name)
            ->assertSee($user->role->label());

        if ($role === Role::Admin) {
            $response->assertSee('Jobs')->assertSee('Document Scanner')->assertSee('Ask TuklasBot');
        } elseif ($role === Role::Youth) {
            $response->assertSee('<span>Work</span>', false);
            $this->actingAs($user)
                ->get(route('scanner.index'))
                ->assertOk()
                ->assertSee('PESO AI')
                ->assertSee('Document Scanner');
        } else {
            $response->assertDontSee('PESO AI')->assertDontSee('Document Scanner');
        }

        if ($isPESOAdmin) {
            $response->assertSee('Users')->assertDontSee('<span>Manage users</span>', false);
        } else {
            $response->assertDontSee('Manage users');
        }
    }

    public function test_tesda_admin_uses_the_grouped_sidebar_and_keeps_existing_training_pages_as_tabs(): void
    {
        $tesdaAdmin = User::factory()->create([
            'role' => Role::TesdaAdmin,
            'is_active' => true,
            'email_verified_at' => now(),
        ]);

        $response = $this->actingAs($tesdaAdmin)->get(route('trainer.programs.index'))->assertOk();
        $navigation = $this->workspaceNavigation($response->getContent());
        $pageTabs = $this->workspacePageTabs($response->getContent());

        foreach (['Overview', 'Training', 'Communication', 'Account'] as $label) {
            $this->assertStringContainsString('<span>'.$label.'</span>', $navigation, $label.' sidebar item');
        }
        foreach (['Centers', 'My courses', 'Course catalog', 'Assign trainers', 'Training dates', 'Training requests', 'Assessment results', 'Scholarships'] as $label) {
            $this->assertStringContainsString('>'.$label.'</a>', $pageTabs, $label.' training tab');
        }
        foreach (['Messages', 'Notifications', 'Profile'] as $label) {
            $this->assertStringContainsString('>'.$label.'</a>', $this->workspacePageTabsForRoute($tesdaAdmin, $label));
        }

        $this->assertStringContainsString('href="'.route('centers.index').'"', $pageTabs);
        $this->assertStringContainsString('href="'.route('trainer.programs.index').'"', $pageTabs);
        $this->assertStringContainsString('href="'.route('center-trainers.index').'"', $pageTabs);
        $this->assertStringContainsString('href="'.route('sessions.index').'"', $pageTabs);
        $this->assertStringContainsString('href="'.route('applications.index').'"', $pageTabs);
        $this->assertStringContainsString('href="'.route('assessments.index').'"', $pageTabs);
        $this->assertStringContainsString('href="'.route('scholarships.index').'"', $pageTabs);
        $this->assertStringContainsString('tk-sidebar--admin', $response->getContent());
        $this->assertStringContainsString('tk-admin-page-tab is-active', $pageTabs);
        $this->assertSame(1, substr_count($navigation, '<span>Training</span>'), 'Training sidebar item count');
        $response->assertSee('Ask TuklasBot')->assertSee('href="'.route('tuklasbot.index').'"', false);
    }

    public function test_center_assigned_tesda_uses_the_same_grouped_navigation(): void
    {
        $center = TrainingCenter::factory()->create();
        $centerTesda = User::factory()->create([
            'role' => Role::TesdaAdmin,
            'is_active' => true,
            'email_verified_at' => now(),
            'training_center_id' => $center->id,
        ]);

        $response = $this->actingAs($centerTesda)->get(route('centers.index'))->assertOk();
        $navigation = $this->workspaceNavigation($response->getContent());

        foreach (['Overview', 'Training', 'Communication', 'Account'] as $label) {
            $this->assertStringContainsString('<span>'.$label.'</span>', $navigation, $label.' sidebar item');
        }
        foreach (['Centers', 'My courses', 'Course catalog', 'Assign trainers', 'Training dates', 'Training requests', 'Assessment results', 'Scholarships'] as $label) {
            $this->assertStringContainsString('>'.$label.'</a>', $this->workspacePageTabs($response->getContent()), $label.' training tab');
        }
        $this->assertStringContainsString('tk-sidebar--admin', $response->getContent());
        $this->assertSame(1, substr_count($navigation, '<span>Training</span>'), 'Training sidebar item count');
        $this->assertSame('TESDA', $centerTesda->role->label());
    }

    public function test_career_seeker_menu_groups_all_existing_links_once_and_shows_floating_chat(): void
    {
        $youth = User::factory()->create([
            'role' => Role::Youth,
            'is_active' => true,
            'email_verified_at' => now(),
        ]);

        $this->completeAssessment($youth);
        $response = $this->actingAs($youth)->get(route('tesda.index'))->assertOk();
        $navigation = $this->workspaceNavigation($response->getContent());
        $pageTabs = $this->workspacePageTabs($response->getContent());

        foreach (['Overview', 'Training', 'Work', 'Communication', 'Account'] as $label) {
            $this->assertStringContainsString('<span>'.$label.'</span>', $navigation, $label.' sidebar item');
        }
        foreach (['Courses', 'Scholarships', 'Training dates', 'My requests', 'My results'] as $label) {
            $this->assertStringContainsString('>'.$label.'</a>', $pageTabs, $label.' training tab');
        }
        $this->assertStringContainsString('href="'.route('tesda.index').'"', $pageTabs);
        $this->assertStringNotContainsString('<span>TuklasBot</span>', $navigation);
        $response->assertSee('Ask TuklasBot')->assertSee('href="'.route('tuklasbot.index').'"', false);

        $this->assertSame(1, substr_count($navigation, '<span>Training</span>'), 'Training sidebar item count');
    }

    private function workspaceNavigation(string $html): string
    {
        preg_match('/<nav class="tk-tabs tk-tabs--workspace".*?<\/nav>/s', $html, $matches);

        return $matches[0] ?? '';
    }

    private function completeAssessment(User $user): void
    {
        $user->youthProfile()->create(['interests' => ['Agriculture'], 'assessment_preferences' => []]);
    }

    private function workspacePageTabs(string $html): string
    {
        preg_match('/<nav class="tk-admin-page-tabs".*?<\/nav>/s', $html, $matches);

        return preg_replace('/>\s+([^<]+?)\s+</', '>$1<', $matches[0] ?? '') ?? '';
    }

    private function workspacePageTabsForRoute(User $user, string $label): string
    {
        $route = match ($label) {
            'Messages' => 'messages.index',
            'Notifications' => 'notifications.index',
            'Profile' => 'profile.show',
        };
        $response = $this->actingAs($user)->get(route($route))->assertOk();

        return $this->workspacePageTabs($response->getContent());
    }

    public function test_youth_dashboard_shows_a_job_role_from_their_latest_scan(): void
    {
        $youth = User::factory()->create();
        $youth->role = Role::Youth;
        $youth->is_active = true;
        $youth->email_verified_at = now();
        $youth->save();
        $this->completeAssessment($youth);

        DocumentScan::factory()->for($youth)->create([
            'result' => ['job_roles' => ['Community Health Worker']],
        ]);

        $this->actingAs($youth)
            ->get(route('youth.dashboard'))
            ->assertOk()
            ->assertSee('Your career insights')
            ->assertSee('Suggested job roles')
            ->assertSee('AI job matches')
            ->assertSee('Community Health Worker');
    }

    public function test_youth_dashboard_shows_ai_tesda_recommendations_from_latest_scan(): void
    {
        $youth = User::factory()->create();
        $youth->role = Role::Youth;
        $youth->is_active = true;
        $youth->email_verified_at = now();
        $youth->save();
        $this->completeAssessment($youth);

        DocumentScan::factory()->for($youth)->create([
            'result' => [
                'tesdaRecommendations' => [
                    'Cookery (NC II) — Could fit because your certificate shows food preparation; builds kitchen skills.',
                ],
            ],
        ]);

        $this->actingAs($youth)
            ->get(route('youth.dashboard'))
            ->assertOk()
            ->assertSee('AI TESDA recommendations')
            ->assertSee('Cookery (NC II)')
            ->assertDontSee('No TESDA qualification was saved with your latest scan.');
    }

    public function test_youth_dashboard_explains_when_latest_scan_has_no_tesda_match(): void
    {
        $youth = User::factory()->create();
        $youth->role = Role::Youth;
        $youth->is_active = true;
        $youth->email_verified_at = now();
        $youth->save();
        $this->completeAssessment($youth);

        DocumentScan::factory()->for($youth)->create([
            'result' => ['tesdaRecommendations' => []],
        ]);

        $this->actingAs($youth)
            ->get(route('youth.dashboard'))
            ->assertOk()
            ->assertSee('No TESDA qualification was saved with your latest scan.')
            ->assertDontSee('Scan a resume or certificate to get AI TESDA recommendations based on your documented skills.');
    }

    public function test_youth_overview_shows_skill_gaps_and_open_learning_resources_from_their_scan(): void
    {
        $youth = User::factory()->create();
        $youth->role = Role::Youth;
        $youth->is_active = true;
        $youth->email_verified_at = now();
        $youth->save();
        $this->completeAssessment($youth);

        DocumentScan::factory()->for($youth)->create([
            'result' => [
                'jobRecommendations' => [[
                    'title' => 'Junior Web Developer',
                    'reason' => 'Your scan shows basic web skills.',
                    'evidence' => 'HTML and CSS',
                ]],
                'skillGaps' => ['JavaScript fundamentals'],
                'learningRecommendations' => [[
                    'title' => 'JavaScript Algorithms and Data Structures',
                    'reason' => 'Practice JavaScript fundamentals with free lessons.',
                    'learningSite' => 'freeCodeCamp (freecodecamp.org)',
                    'directUrl' => 'https://www.freecodecamp.org/learn/',
                ]],
            ],
        ]);

        $this->actingAs($youth)
            ->get(route('youth.dashboard'))
            ->assertOk()
            ->assertSee('Junior Web Developer')
            ->assertSee('JavaScript fundamentals')
            ->assertSee('Free learning and open-source practice')
            ->assertSee('freeCodeCamp (freecodecamp.org)')
            ->assertSee('href="https://www.freecodecamp.org/learn/"', false);
    }

    public function test_non_https_learning_links_are_not_rendered_as_clickable_urls(): void
    {
        $youth = User::factory()->create();
        $youth->role = Role::Youth;
        $youth->is_active = true;
        $youth->email_verified_at = now();
        $youth->save();
        $this->completeAssessment($youth);

        DocumentScan::factory()->for($youth)->create([
            'result' => [
                'learningRecommendations' => [[
                    'title' => 'Unsafe link test',
                    'directUrl' => 'javascript:alert(1)',
                ]],
            ],
        ]);

        $this->actingAs($youth)
            ->get(route('youth.dashboard'))
            ->assertOk()
            ->assertSee('Unsafe link test')
            ->assertDontSee('href="javascript:alert(1)"', false);
    }

    public function test_peso_job_matches_show_only_the_signed_in_users_scans_to_non_admins(): void
    {
        $youth = User::factory()->create();
        $youth->role = Role::Youth;
        $youth->is_active = true;
        $youth->email_verified_at = now();
        $youth->save();
        $this->completeAssessment($youth);
        $otherYouth = User::factory()->create();
        $otherYouth->role = Role::Youth;
        $otherYouth->is_active = true;
        $otherYouth->email_verified_at = now();
        $otherYouth->save();

        DocumentScan::factory()->for($youth)->create([
            'original_name' => 'my-resume.pdf',
            'result' => ['jobRecommendations' => [['title' => 'My Career Match']]],
        ]);
        DocumentScan::factory()->for($otherYouth)->create([
            'original_name' => 'other-resume.pdf',
            'result' => ['jobRecommendations' => [['title' => 'Private Career Match']]],
        ]);

        $this->actingAs($youth)
            ->get(route('peso.index'))
            ->assertOk()
            ->assertSee('My Career Match')
            ->assertSee('my-resume.pdf')
            ->assertDontSee('Private Career Match')
            ->assertDontSee('other-resume.pdf');
    }
}
