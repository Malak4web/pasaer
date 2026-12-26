<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('readers', function (Blueprint $table) {
            $table->id();
            $table->string('name', 120);
            $table->string('phone', 32)->unique();
            $table->string('password');
            $table->timestamp('last_login_at')->nullable();
            $table->timestamps();
        });

        Schema::create('reader_tokens', function (Blueprint $table) {
            $table->id();
            $table->foreignId('reader_id')->constrained('readers')->cascadeOnDelete();
            $table->string('token_hash', 64)->unique();
            $table->timestamp('last_used_at')->nullable();
            $table->timestamps();
        });

        Schema::create('study_notes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('reader_id')->constrained('readers')->cascadeOnDelete();
            $table->string('client_id', 64);
            $table->string('title', 255)->default('ملاحظة علمية');
            $table->longText('body')->nullable();
            $table->json('citations')->nullable();
            $table->unsignedBigInteger('updated_at_ms')->default(0);
            $table->timestamps();

            $table->unique(['reader_id', 'client_id']);
            $table->index(['reader_id', 'updated_at_ms']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('study_notes');
        Schema::dropIfExists('reader_tokens');
        Schema::dropIfExists('readers');
    }
};
