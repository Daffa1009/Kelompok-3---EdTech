<?php

namespace Database\Factories;

use App\Models\Enrollment;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends \Illuminate\Database\Eloquent\Factories\Factory<\App\Models\Transaction>
 */
class TransactionFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $amount = fake()->numberBetween(1, 20) * 5000;

        return [
            'enrollment_id' => Enrollment::factory(),
            'order_id' => 'AJR-'.fake()->unique()->numerify('########'),
            'amount' => $amount,
            'platform_fee' => (int) round($amount * 0.15),
            'snap_token' => null,
            'redirect_url' => null,
            'payment_provider' => 'midtrans',
            'status' => 'pending',
            'paid_at' => null,
            'raw_notification' => null,
        ];
    }

    public function paid(): static
    {
        return $this->state(fn () => [
            'status' => 'paid',
            'paid_at' => now(),
        ]);
    }
}
