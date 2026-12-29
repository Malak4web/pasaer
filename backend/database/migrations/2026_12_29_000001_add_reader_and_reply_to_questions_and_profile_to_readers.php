<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('questions', function (Blueprint $table) {
            $table->foreignId('reader_id')->nullable()->after('id')->constrained('readers')->nullOnDelete();
            $table->text('answer')->nullable()->after('admin_note');
            $table->timestamp('answered_at')->nullable()->after('answer');
            $table->timestamp('answer_read_at')->nullable()->after('answered_at');

            $table->index(['reader_id', 'created_at']);
        });

        Schema::table('readers', function (Blueprint $table) {
            $table->string('city', 100)->nullable()->after('phone');
            $table->string('bio', 300)->nullable()->after('city');
            $table->unsignedSmallInteger('daily_quran_goal')->default(5)->after('bio');
            $table->json('preferences')->nullable()->after('daily_quran_goal');
        });
    }

    public function down(): void
    {
        Schema::table('questions', function (Blueprint $table) {
            $table->dropIndex(['reader_id', 'created_at']);
            $table->dropConstrainedForeignId('reader_id');
            $table->dropColumn(['answer', 'answered_at', 'answer_read_at']);
        });

        Schema::table('readers', function (Blueprint $table) {
            $table->dropColumn(['city', 'bio', 'daily_quran_goal', 'preferences']);
        });
    }
};
