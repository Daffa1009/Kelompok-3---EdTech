<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('class_sessions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('tutor_id')->constrained('users')->cascadeOnDelete();
            $table->string('title');
            $table->string('subject')->index();
            $table->text('description')->nullable();
            $table->dateTime('start_time')->index();
            $table->unsignedSmallInteger('duration_minutes');
            $table->unsignedSmallInteger('quota');
            $table->unsignedInteger('price')->default(0);
            $table->string('status')->default('scheduled');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('class_sessions');
    }
};
