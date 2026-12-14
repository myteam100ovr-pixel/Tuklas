<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('youth_profiles', function (Blueprint $table) {
            $table->string('municipality', 40)->nullable()->after('user_id');
        });

        DB::table('youth_profiles')->select(['id', 'barangay'])->orderBy('id')->chunkById(200, function ($profiles): void {
            foreach ($profiles as $profile) {
                if (preg_match('/^(.*),\s*(Bugallon|Lingayen)$/', (string) $profile->barangay, $matches) !== 1) {
                    continue;
                }

                DB::table('youth_profiles')->where('id', $profile->id)->update([
                    'municipality' => $matches[2],
                    'barangay' => trim($matches[1]),
                ]);
            }
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('youth_profiles', function (Blueprint $table) {
            $table->dropColumn('municipality');
        });
    }
};
