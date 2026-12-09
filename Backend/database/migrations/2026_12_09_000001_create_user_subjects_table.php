<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_subjects', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')
                ->constrained('users')
                ->cascadeOnDelete();
            $table->string('subject', 50);
            $table->string('kind', 20);
            $table->timestamps();

            $table->unique(['user_id', 'subject', 'kind']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_subjects');
    }
};
