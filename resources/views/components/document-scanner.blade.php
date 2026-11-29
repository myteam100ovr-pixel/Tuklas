<section class="document-scanner" id="ai-scanner" data-document-scanner data-profile-sync="{{ auth()->user()->hasRole(\App\Enums\Role::Youth) ? 'true' : 'false' }}" data-upload-url="{{ route('document-scans.store') }}" data-history-url="{{ route('document-scans.index') }}" data-outcome-url="{{ route('document-scans.outcomes') }}" data-gemini-ready="{{ filled(config('services.google.gemini_api_key')) ? 'true' : 'false' }}" aria-labelledby="document-scanner-title">
    <div class="document-scanner__workspace">
        <div class="document-scanner__controls">
            <header class="scan-panel-heading"><span>01 / INPUT</span><h3>Upload documents</h3><p>Choose up to five readable documents. Tuklas summarizes each and suggests career next steps when relevant.</p></header>
            <input class="document-scanner__input" data-document-input id="galleryInput" type="file" accept=".pdf,.doc,.docx,image/*" aria-label="Choose documents" multiple>
            <input class="document-scanner__input" data-camera-input id="cameraInput" type="file" accept="image/*" capture="environment" aria-label="Take a document photo">
            <input class="document-scanner__input" data-final-upload-input id="finalUploadInput" name="documents[]" type="file" multiple hidden>
            <button class="document-scanner__dropzone" data-document-choose type="button" aria-describedby="document-file-help">
                <span class="document-scanner__upload-mark" aria-hidden="true">↑</span>
                <span><strong>Drop documents here</strong><small>or click to browse and select multiple files</small><small id="document-file-help">PDF, DOC, DOCX, JPG, PNG, WebP or HEIC · up to 10 MB each · 5 files per scan</small></span>
            </button>
            <button class="document-scanner__camera" data-camera-open type="button">Use camera</button>
            <dialog class="document-scanner__camera-dialog" data-camera-dialog aria-labelledby="document-camera-title">
                <div class="document-scanner__camera-heading"><h3 id="document-camera-title">Capture a document</h3><button type="button" data-camera-close aria-label="Close camera">×</button></div>
                <video data-camera-video autoplay playsinline muted></video>
                <p data-camera-status aria-live="polite">Position the document inside the frame and keep the text in focus.</p>
                <div class="document-scanner__camera-actions"><button type="button" data-camera-capture>Take photo</button><button type="button" data-camera-cancel>{{ __('Cancel') }}</button></div>
            </dialog>
            <div class="document-scanner__selected" data-document-selected aria-live="polite"></div>
            <label class="document-scanner__goal" for="scan-goal">Where would you like to go next? <small>{{ __('Optional') }}</small></label>
            <textarea class="input" id="scan-goal" data-document-goal maxlength="1000" rows="2" placeholder="For example: Find training related to my certificate."></textarea>
            <label class="document-scanner__consent">
                <input type="checkbox" data-document-consent>
                <span>I agree to send the selected files to Google Gemini to scan them.</span>
            </label>
            <button class="document-scanner__submit" data-document-submit type="button" disabled>Choose your document <span aria-hidden="true">↗</span></button>
            <button class="document-scanner__cancel" data-document-cancel type="button" hidden>Cancel scan</button>
            <div class="document-scanner__progress" data-document-progress hidden>
                <div class="document-scanner__progress-copy"><span data-progress-label>Waiting for upload</span><strong data-progress-value>0%</strong></div>
                <div class="document-scanner__progress-track" role="progressbar" aria-label="Document processing progress" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0" data-progress-bar><span></span></div>
            </div>
            <div class="document-scanner__errors" data-document-errors role="alert" aria-live="assertive" @if (!$errors->has('documents') && !$errors->has('documents.*') && !$errors->has('document')) hidden @endif>
                @foreach (array_merge($errors->get('documents'), $errors->get('documents.*'), $errors->get('document')) as $error)
                    <p>{{ $error }}</p>
                @endforeach
            </div>
            <p class="document-scanner__status" data-document-status aria-live="polite"></p>
        </div>

        <div class="document-scanner__results">
            <div class="document-scanner__results-heading"><div><span class="document-scanner__results-label">YOUR LIBRARY</span><h3>Recent scans</h3></div><span class="document-scanner__gemini-mark" aria-label="Powered by Google Gemini">✦</span></div>
            <p class="scan-history-caption">Your saved documents and scan summaries.</p>
            <div class="document-scanner__results-list" data-document-results aria-live="polite"><p class="document-scanner__empty">Your library starts with one document. Completed scans will appear here.</p></div>
        </div>
    </div>

    <div class="document-scanner__intro">
        <p class="document-scanner__eyebrow"><span aria-hidden="true">✦</span> Powered by Google Gemini</p>
        <h2 id="document-scanner-title">Turn your documents into a next step.</h2>
        <p>Upload a readable PDF, DOCX, or image. Tuklas will summarize its contents and offer career or training ideas when the document supports them.</p>
        <details class="scan-data-note">
        <summary>Before you scan: your data and AI guidance</summary>
        <div class="document-scanner__privacy"><span aria-hidden="true">↗</span><span>Your file is temporarily stored and sent to Google Gemini, then deleted after processing. The scan summary and readable facts are saved in your account. Resume skills are added to your profile only for resume and certificate scans.</span></div>
        <div class="document-scanner__privacy" role="note"><span aria-hidden="true">!</span><span>Gemini is an AI and may misread a document or suggest an unsuitable career or TESDA program. Skill percentages show documented skills from a listed set of role skills, not your chance of being hired. Check the details and confirm training and assessment requirements with TESDA or the provider.</span></div>
        <a href="{{ route('policy.show') }}">Read the privacy notice ↗</a>
        </details>
        @unless (filled(config('services.google.gemini_api_key')))
            <p class="document-scanner__setup" role="status">Scanning is currently unavailable. Ask your administrator to connect the AI service.</p>
        @endunless
    </div>

    <section class="document-scanner__latest" id="scan-report" data-latest-analysis aria-live="polite" aria-labelledby="document-latest-title">
        <div class="document-scanner__latest-heading">
            <div>
                <span class="document-scanner__results-label">02 / YOUR DIRECTION</span>
                <h3 id="document-latest-title">Your career report</h3>
            </div>
            <span class="document-scanner__gemini-mark" aria-label="Powered by Google Gemini">✦</span>
        </div>
        <p class="document-scanner__latest-empty">Your report will bring together career ideas, skills to build, and learning options. Upload a document above to begin.</p>
    </section>
</section>
