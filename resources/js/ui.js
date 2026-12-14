import './locale.js';
import './theme.js';

const loadFeature = (selector, load) => {
    if (document.querySelector(selector)) void load();
};

loadFeature('[data-password-strength-form]', () => import('./admin-user-password.js'));
loadFeature('[data-tesda-account-form]', () => import('./admin-user-role.js'));
loadFeature('[data-qualification-catalog], [data-provider-directory]', () => import('./tesda-catalog.js'));
loadFeature('[data-career-chat]', () => import('./career-chat.js'));
loadFeature('[data-auth-carousel]', () => import('./auth-carousel.js'));
loadFeature('[data-legal-open]', () => import('./auth-legal-dialog.js'));
loadFeature('[data-assessment-walkthrough]', () => import('./assessment-walkthrough.js'));
loadFeature('[data-scholarship-review-form], [data-review-edit]', () => import('./scholarship-review.js'));
loadFeature('[data-training-schedule-form]', () => import('./training-schedule.js'));
loadFeature('input[type="date"], input[type="datetime-local"], input[type="time"]', () => import('./date-time-picker.js'));

if (document.body.classList.contains('tk-workspace') && document.body.hasAttribute('data-workspace-user')) {
    void import('./echo.js').then(() => {
        void import('./workspace-sync.js');
        loadFeature('[data-message-thread]', () => import('./direct-messages.js'));
    });
}

const initializeRegistrationLocation = (root = document) => {
    const locationFields = root.querySelector('[data-registration-location]');
    if (!locationFields || locationFields.dataset.initialized === 'true') return;

    const municipalitySelect = locationFields.querySelector('#municipality');
    const barangaySelect = locationFields.querySelector('#barangay_selection');
    const savedLocation = locationFields.querySelector('#barangay');

    const populateBarangays = (municipality, selectedBarangay = '') => {
        const selectedMunicipality = Array.from(municipalitySelect.options)
            .find((option) => option.value === municipality);
        const barangays = selectedMunicipality?.dataset.barangays.split('|').filter(Boolean) || [];
        const prompt = new Option(
            municipality ? 'Choose a barangay' : 'Choose municipality first',
            '',
            true,
            true,
        );
        prompt.disabled = true;
        barangaySelect.replaceChildren(prompt);
        barangaySelect.disabled = barangays.length === 0;

        barangays.forEach((barangay) => {
            barangaySelect.add(new Option(barangay, barangay));
        });

        barangaySelect.value = barangays.includes(selectedBarangay) ? selectedBarangay : '';
        savedLocation.value = barangaySelect.value ? `${barangaySelect.value}, ${municipality}` : '';
    };

    municipalitySelect.addEventListener('change', () => {
        populateBarangays(municipalitySelect.value);
    });

    barangaySelect.addEventListener('change', () => {
        savedLocation.value = barangaySelect.value
            ? `${barangaySelect.value}, ${municipalitySelect.value}`
            : '';
    });

    const previousLocation = savedLocation.value.match(/^(.+),\s*(Bugallon|Lingayen)$/);
    const previousMunicipality = previousLocation && Array.from(municipalitySelect.options)
        .find((option) => option.value === previousLocation[2]);
    const previousBarangays = previousMunicipality?.dataset.barangays.split('|').filter(Boolean) || [];

    if (previousLocation && previousBarangays.includes(previousLocation[1])) {
        municipalitySelect.value = previousLocation[2];
        populateBarangays(previousLocation[2], previousLocation[1]);
    } else {
        populateBarangays('');
    }

    locationFields.dataset.initialized = 'true';
};

document.addEventListener('click', (event) => {
    const toggle = event.target.closest('[data-auth-password-toggle]');
    if (!toggle) return;
    const input = document.getElementById(toggle.getAttribute('aria-controls'));
    if (!input) return;

    const showing = input.type === 'password';
    input.type = showing ? 'text' : 'password';
    toggle.querySelector('[data-auth-password-hidden]').hidden = showing;
    toggle.querySelector('[data-auth-password-visible]').hidden = !showing;
    toggle.setAttribute('aria-pressed', String(showing));
    toggle.setAttribute('aria-label', `${showing ? 'Hide' : 'Show'} password`);
    toggle.setAttribute('title', `${showing ? 'Hide' : 'Show'} password`);
});

document.addEventListener('input', (event) => {
    const input = event.target.closest('[data-two-factor-code]');
    if (!input) return;

    input.value = input.value.replace(/\D/g, '').slice(0, 6);
});

const showNavigationLoading = (message) => {
    document.body.dataset.navigationLoading = message;
    const status = document.getElementById('tk-navigation-status');
    if (status) {
        status.textContent = message;
        status.hidden = false;
    }
    document.querySelector('main')?.setAttribute('aria-busy', 'true');
};
window.addEventListener('pageshow', () => {
    delete document.body.dataset.navigationLoading;
    const status = document.getElementById('tk-navigation-status');
    if (status) status.hidden = true;
    document.querySelector('main')?.removeAttribute('aria-busy');
});
document.addEventListener('click', (event) => {
    const link = event.target.closest('a[href]');
    if (!link || !document.body.classList.contains('tk-workspace') || event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || link.hasAttribute('download') || (link.target && link.target !== '_self')) return;
    const destination = new URL(link.href, location.href);
    if (!['http:', 'https:'].includes(destination.protocol) || destination.origin !== location.origin || destination.href === location.href || (destination.pathname === location.pathname && destination.search === location.search)) return;
    event.preventDefault();
    showNavigationLoading('Opening page…');
    requestAnimationFrame(() => requestAnimationFrame(() => { location.href = destination.href; }));
});
document.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-menu-btn]');
    document.querySelectorAll('[data-menu]').forEach((menu) => {
        const pop = menu.querySelector('[data-menu-pop]');
        const toggle = menu.querySelector('[data-menu-btn]');
        const mine = btn && menu.contains(btn);
        const open = mine ? pop.hidden : false;
        pop.hidden = !open;
        toggle.setAttribute('aria-expanded', String(open));
    });
});
document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape') return;
    document.querySelectorAll('[data-menu-pop]').forEach((p) => { p.hidden = true; });
    document.querySelectorAll('[data-menu-btn]').forEach((b) => b.setAttribute('aria-expanded', 'false'));
});

let activeWorkspaceTabs;
let revealActiveTab;

const initializeWorkspaceContent = (root = document) => {
const dob = root.querySelector('#date_of_birth');
const ageOutput = root.querySelector('[data-calculated-age]');
if (dob && ageOutput) {
    const updateAge = () => {
        const parts = dob.value.split('-').map(Number);
        const birth = parts.length === 3 ? new Date(parts[0], parts[1] - 1, parts[2]) : null;
        const today = new Date();
        if (!birth || Number.isNaN(birth.getTime()) || birth > today) {
            ageOutput.textContent = '';
            return;
        }
        let age = today.getFullYear() - birth.getFullYear();
        if (today.getMonth() < birth.getMonth() || (today.getMonth() === birth.getMonth() && today.getDate() < birth.getDate())) age -= 1;
        ageOutput.textContent = `Age: ${age} years old`;
    };
    dob.addEventListener('input', updateAge);
    updateAge();
}
const guardian = root.querySelector('[data-guardian]');
if (dob && guardian) {
    const update = () => {
        const v = dob.value ? new Date(dob.value) : null;
        let minor = false;
        if (v && !Number.isNaN(v.getTime())) {
            const now = new Date();
            let age = now.getFullYear() - v.getFullYear();
            if (now < new Date(now.getFullYear(), v.getMonth(), v.getDate())) age -= 1;
            minor = age < 18;
        }
        guardian.hidden = !minor;
        guardian.querySelectorAll('input').forEach((i) => { i.required = minor; });
    };
    dob.addEventListener('input', update);
    update();
}

if (revealActiveTab) window.removeEventListener('resize', revealActiveTab);
activeWorkspaceTabs = root.querySelector('.tk-tabs--workspace');
const workspaceTabs = activeWorkspaceTabs;
if (workspaceTabs) {
    revealActiveTab = () => {
        const activeTab = workspaceTabs.querySelector('.tk-tab.is-active');
        if (!activeTab || workspaceTabs.scrollWidth <= workspaceTabs.clientWidth) return;
        const tabBounds = activeTab.getBoundingClientRect();
        const navBounds = workspaceTabs.getBoundingClientRect();
        workspaceTabs.scrollLeft += tabBounds.left - navBounds.left
            - (workspaceTabs.clientWidth - tabBounds.width) / 2;
    };
    document.fonts.ready.then(revealActiveTab);
    window.addEventListener('resize', revealActiveTab);
}
};

initializeWorkspaceContent();
initializeRegistrationLocation();

document.addEventListener('change', (event) => {
    const supportGroup = event.target.closest('[data-assessment-support]');
    if (supportGroup) {
        const noAdditionalSupport = supportGroup.querySelector('[data-no-additional-support]');
        if (event.target.matches('[data-no-additional-support]') && noAdditionalSupport.checked) {
            supportGroup.querySelectorAll('input[name="support_needs[]"]').forEach((input) => {
                if (input !== noAdditionalSupport) input.checked = false;
            });
        } else if (event.target.matches('input[name="support_needs[]"]') && event.target.checked) {
            noAdditionalSupport.checked = false;
        }
    }

    const skillsGroup = event.target.closest('[data-assessment-skills]');
    if (skillsGroup) {
        const noPriorExperience = skillsGroup.querySelector('[data-no-prior-experience]');
        if (event.target.matches('[data-no-prior-experience]') && noPriorExperience.checked) {
            skillsGroup.querySelectorAll('input[name="skills[]"]').forEach((input) => { input.checked = false; });
        } else if (event.target.matches('input[name="skills[]"]') && event.target.checked) {
            noPriorExperience.checked = false;
        }
    }

    const choiceGroup = event.target.closest('[data-assessment-skills], [data-assessment-interests], [data-assessment-support]');
    choiceGroup?.querySelector('[data-assessment-choice-error]')?.remove();
});

document.addEventListener('submit', (event) => {
    const form = event.target.closest('.assessment-form');
    if (!form) return;

    const requirements = [
        ['[data-assessment-skills]', 'Select at least one practiced skill, or choose the no prior experience option.', 'input[name="skills[]"]:checked, [data-no-prior-experience]:checked'],
        ['[data-assessment-interests]', 'Choose at least one interest to get personalized recommendations.', 'input[name="interests[]"]:checked'],
        ['[data-assessment-support]', 'Choose a support preference, including “No additional support needed right now.”', 'input[name="support_needs[]"]:checked'],
    ];

    for (const [groupSelector, message, selectedSelector] of requirements) {
        const group = form.querySelector(groupSelector);
        if (!group || group.querySelector(selectedSelector)) continue;

        event.preventDefault();
        let error = group.querySelector('[data-assessment-choice-error]');
        if (!error) {
            error = document.createElement('p');
            error.className = 'assessment-choice-error';
            error.dataset.assessmentChoiceError = '';
            error.setAttribute('role', 'alert');
            group.append(error);
        }
        error.textContent = message;
        group.querySelector('input')?.focus();
        group.scrollIntoView({ behavior: 'smooth', block: 'center' });
        return;
    }
});

window.addEventListener('tuklas:content-refreshed', (event) => {
    initializeWorkspaceContent(event.detail?.main || document);
    initializeRegistrationLocation(event.detail?.main || document);
});

let userSearchTimer;
let userSearchRequest = 0;

const updateUserSearch = async (form) => {
    const input = form.querySelector('[data-users-search-input]');
    const directory = document.querySelector('.users-directory');
    if (!input || !directory) return;

    clearTimeout(userSearchTimer);
    const requestId = ++userSearchRequest;
    const parameters = new URLSearchParams(new FormData(form));
    const searchTerm = input.value.trim();
    if (searchTerm) parameters.set('q', searchTerm);
    else parameters.delete('q');
    const destination = new URL(form.action, window.location.href);
    destination.search = parameters.toString();
    directory.setAttribute('aria-busy', 'true');

    try {
        const response = await fetch(destination, {
            credentials: 'same-origin',
            headers: { Accept: 'text/html' },
        });
        if (!response.ok || requestId !== userSearchRequest) return;

        const page = new DOMParser().parseFromString(await response.text(), 'text/html');
        const nextDirectory = page.querySelector('.users-directory');
        const nextCount = page.querySelector('[data-user-search-count]');
        if (!nextDirectory || !nextCount || requestId !== userSearchRequest) return;

        directory.replaceWith(nextDirectory);
        form.querySelector('[data-user-search-count]').textContent = nextCount.textContent;
        const clearLink = form.querySelector('[data-users-search-clear]');
        clearLink.hidden = !searchTerm;
        const clearDestination = new URL(form.action, window.location.href);
        const status = parameters.get('status');
        if (status) clearDestination.searchParams.set('status', status);
        clearLink.href = clearDestination;
        window.history.replaceState(window.history.state, '', destination);
    } catch {
        // Keep the current results visible if the search request fails.
    } finally {
        if (requestId === userSearchRequest) {
            document.querySelector('.users-directory')?.removeAttribute('aria-busy');
        }
    }
};

document.addEventListener('input', (event) => {
    if (!event.target.matches('[data-users-search-input]')) return;
    const form = event.target.closest('[data-users-search-form]');
    if (!form) return;
    clearTimeout(userSearchTimer);
    userSearchRequest++;
    document.querySelector('.users-directory')?.removeAttribute('aria-busy');
    userSearchTimer = setTimeout(() => updateUserSearch(form), 180);
});

document.addEventListener('submit', (event) => {
    const form = event.target.closest('[data-users-search-form]');
    if (!form) return;
    event.preventDefault();
    updateUserSearch(form);
});

document.addEventListener('click', (event) => {
    const clearLink = event.target.closest('[data-users-search-clear]');
    if (!clearLink) return;
    const form = clearLink.closest('[data-users-search-form]');
    const input = form?.querySelector('[data-users-search-input]');
    if (!form || !input) return;
    event.preventDefault();
    input.value = '';
    updateUserSearch(form);
});
