(() => {
    'use strict';
    const radar = document.querySelector('.zy-radar');
    const sides = radar.querySelectorAll('.zr-side');
    const blips = radar.querySelectorAll('.blip');

    function updateTarget(index, speed, plate) {
        const side = sides[index];
        const found = Number.isFinite(speed);
        side.classList.toggle('empty', !found);
        side.querySelector('.zr-value').textContent = found ? speed : '—';
        side.querySelector('.zr-plate').textContent = found ? plate || '—' : 'Kein Ziel';
        blips[index].style.display = found ? '' : 'none';
    }

    window.addEventListener('message', ({data}) => {
        if (!data || data.action !== 'patrolRadar') return;
        radar.hidden = !data.visible;
        if (radar.hidden) return;
        const held = data.held === true;
        radar.classList.toggle('compact', data.compact === true);
        radar.classList.toggle('held', held);
        updateTarget(0, data.frontSpeed, data.frontPlate);
        updateTarget(1, data.rearSpeed, data.rearPlate);
        radar.querySelector('.zr-scope').toggleAttribute('hidden', held);
        radar.querySelector('.zr-lock').toggleAttribute('hidden', !held);
        radar.querySelector('.zr-state').textContent = held ? 'FIXIERT' : 'LIVE';
    });
})();
