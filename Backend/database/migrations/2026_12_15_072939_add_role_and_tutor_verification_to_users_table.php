<?php

use App\Support\LegacyRoleMigrator;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('role', 20)->default('student')->index()->after('password');
            $table->string('tutor_status', 20)->nullable()->index()->after('role');
            $table->text('rejection_reason')->nullable()->after('tutor_status');
            $table->timestamp('verified_at')->nullable()->after('rejection_reason');
            $table->foreignId('verified_by')
                ->nullable()
                ->after('verified_at')
                ->constrained('users')
                ->nullOnDelete();
        });

        $conflicts = (new LegacyRoleMigrator)->run();

        if ($conflicts !== []) {
            fwrite(STDERR, PHP_EOL.'[migrasi peran] User dengan sesi DAN enrollment (data dipertahankan): '
                .implode(', ', $conflicts).PHP_EOL);
        }

        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn('is_tutor');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->boolean('is_tutor')->default(false)->after('avatar_path');
        });

        DB::table('users')
            ->where('role', 'tutor')
            ->update(['is_tutor' => true]);

        Schema::table('users', function (Blueprint $table) {
            $table->dropForeign(['verified_by']);
            $table->dropColumn([
                'role',
                'tutor_status',
                'rejection_reason',
                'verified_at',
                'verified_by',
            ]);
        });
    }
};
