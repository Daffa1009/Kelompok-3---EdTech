<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('avatar_path')->nullable()->after('password');
            $table->boolean('is_tutor')->default(false)->after('avatar_path');
            $table->text('bio')->nullable()->after('is_tutor');
            $table->decimal('rating_avg', 3, 2)->default(0)->after('bio');
            $table->unsignedInteger('rating_count')->default(0)->after('rating_avg');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn([
                'avatar_path',
                'is_tutor',
                'bio',
                'rating_avg',
                'rating_count',
            ]);
        });
    }
};
