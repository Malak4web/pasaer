<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('search_logs', function (Blueprint $table) {
            $table->id();
            $table->string('query', 120);
            $table->string('normalized_query', 120)->unique();
            $table->unsignedInteger('results_count')->default(0);
            $table->unsignedBigInteger('hits')->default(1);
            $table->timestamp('last_searched_at')->nullable();
            $table->timestamps();

            $table->index(['results_count', 'hits']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('search_logs');
    }
};
