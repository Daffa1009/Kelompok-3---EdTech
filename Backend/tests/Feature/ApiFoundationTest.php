<?php

namespace Tests\Feature;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

class ApiFoundationTest extends TestCase
{
    public function test_ping_mengembalikan_status_ok(): void
    {
        $this->getJson('/api/ping')
            ->assertOk()
            ->assertExactJson([
                'data' => [
                    'status' => 'ok',
                ],
            ]);
    }

    public function test_route_api_tidak_dikenal_dijawab_json(): void
    {
        $this->getJson('/api/tidak-ada')
            ->assertNotFound()
            ->assertJson([
                'code' => 'not_found',
            ]);
    }

    public function test_format_error_validasi_422(): void
    {
        Route::post('/api/_test-validation', function (Request $request) {
            $request->validate([
                'email' => ['required', 'email'],
                'password' => ['required', 'min:6'],
            ]);
        });

        $this->postJson('/api/_test-validation', [])
            ->assertStatus(422)
            ->assertJsonStructure([
                'message',
                'errors' => ['email', 'password'],
            ])
            ->assertJsonPath('errors.email.0', 'email wajib diisi.');
    }
}
