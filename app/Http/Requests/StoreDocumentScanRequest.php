<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

class StoreDocumentScanRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'goal' => ['nullable', 'string', 'max:1000'],
            'document_type' => ['sometimes', 'required', 'in:resume,certificate,study_material,other'],
            'documents' => ['required_without_all:document,file', 'array', 'min:1', 'max:5'],
            'documents.*' => [
                'file',
                'mimes:pdf,doc,docx,jpg,jpeg,png,webp,heic',
                'extensions:pdf,doc,docx,jpg,jpeg,png,webp,heic',
                'max:10240',
            ],
            'document' => ['required_without_all:documents,file', 'file', 'mimes:pdf,doc,docx,jpg,jpeg,png,webp,heic', 'extensions:pdf,doc,docx,jpg,jpeg,png,webp,heic', 'max:10240'],
            'file' => ['required_without_all:documents,document', 'file', 'mimes:pdf,doc,docx,jpg,jpeg,png,webp,heic', 'extensions:pdf,doc,docx,jpg,jpeg,png,webp,heic', 'max:10240'],
        ];
    }

    /** @return array<string, string> */
    public function messages(): array
    {
        $uploadLimit = (string) ini_get('upload_max_filesize');
        $messages = [
            'documents.*.uploaded' => "PHP could not receive this file. The upload_max_filesize limit is {$uploadLimit}.",
            'document.uploaded' => "PHP could not receive this file. The upload_max_filesize limit is {$uploadLimit}.",
            'file.uploaded' => "PHP could not receive this file. The upload_max_filesize limit is {$uploadLimit}.",
        ];

        if ($this->requestExceedsPostLimit()) {
            $postLimit = (string) ini_get('post_max_size');
            $message = "The upload request exceeds PHP's post_max_size limit of {$postLimit}. Choose fewer or smaller files.";
            $messages['documents.required_without_all'] = $message;
            $messages['document.required_without_all'] = $message;
            $messages['file.required_without_all'] = $message;
        }

        return $messages;
    }

    private function requestExceedsPostLimit(): bool
    {
        $contentLength = (int) $this->server('CONTENT_LENGTH', 0);
        $configuredLimit = trim((string) ini_get('post_max_size'));
        $unit = strtolower(substr($configuredLimit, -1));
        $size = (float) $configuredLimit;
        $multiplier = match ($unit) {
            'g' => 1024 ** 3,
            'm' => 1024 ** 2,
            'k' => 1024,
            default => 1,
        };
        $limit = (int) ($size * $multiplier);

        return $limit > 0 && $contentLength > $limit;
    }
}
