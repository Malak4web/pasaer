<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('tarteel_sessions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('reader_id')->constrained('readers')->cascadeOnDelete();
            $table->string('client_id', 64);
            $table->unsignedSmallInteger('page');
            $table->string('surah_name', 120)->nullable();
            $table->unsignedTinyInteger('accuracy')->default(100);
            $table->unsignedSmallInteger('correct_count')->default(0);
            $table->unsignedSmallInteger('mistakes_count')->default(0);
            $table->unsignedSmallInteger('peeks_count')->default(0);
            $table->string('engine', 24)->default('webspeech');
            $table->json('mistakes')->nullable();
            $table->unsignedBigInteger('recorded_at_ms');
            $table->timestamps();

            $table->unique(['reader_id', 'client_id']);
            $table->index(['reader_id', 'recorded_at_ms']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tarteel_sessions');
    }
};
