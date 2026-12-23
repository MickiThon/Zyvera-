'use strict';

const $ = id => document.getElementById(id);

const hud = $('hud');
const healthContainer = $('health-container');
const armorOutline = $('armor-outline');

let settings = {};
let previousHealth = null;
let previousArmor = null;

const clamp = (value, min = 0, max = 100) => {
    const number = Number(value);
    return Number.isFinite(number)
        ? Math.min(max, Math.max(min, number))
        : min;
};

const percent = value => Math.round(clamp(value));

const moneyFormat = new Intl.NumberFormat('de-DE', {
    maximumFractionDigits: 0
});

/* Animationen */

function flash(element, className) {
    element.classList.remove(className);
    void element.offsetWidth;
    element.classList.add(className);
}

function setHealth(value) {
    const health = percent(value);

    $('health-fill').style.width = `${health}%`;
    $('health-value').textContent = `${health}%`;

    if (settings.damageFlash !== false &&
        previousHealth !== null && health < previousHealth) {
        flash(healthContainer, 'health-hit');
    }

    previousHealth = health;
}

const sprintRow = $('stamina');
const dogSprint = $('dog-sprint');
const humanAnchor = document.querySelector('#player-status .status-row');
const phases = { ready:'AUSDAUER', run:'LAUFEN', sprint:'SPRINT', recover:'ERHOLUNG', rest:'AUSDAUER', empty:'ERSCHÖPFT' };
const fmtPercent = value => Number.isFinite(value) ? percent(value) + '%' : '–';

const injuryAreas = {
    head:'Kopf', body:'Oberkörper', leftArm:'Linker Arm', rightArm:'Rechter Arm',
    leftLeg:'Linkes Bein', rightLeg:'Rechtes Bein', unknown:'Stelle unbekannt'
};
const dogAreas = {
    ...injuryAreas, body:'Rumpf', leftArm:'Vorderlauf links', rightArm:'Vorderlauf rechts',
    leftLeg:'Hinterlauf links', rightLeg:'Hinterlauf rechts'
};
let injuryKey = '', injuryTimer;
function hideInjuries() {
    clearInterval(injuryTimer);
    injuryTimer = undefined;
    injuryKey = '';
}
function setInjuries(data) {
    const items = Array.isArray(data.injuries) ? data.injuries : [];
    const key = JSON.stringify([data.dog, data.hurt, items]);
    if (key === injuryKey) return;
    hideInjuries();
    injuryKey = key;
    const list = $('v-injuries');
    const count = $('injury-count');
    const areas = data.dog ? dogAreas : injuryAreas;
    const pages = Math.ceil(items.length / 3);
    let page = 0;
    function draw() {
        count.textContent = pages > 1 ? (page + 1) + ' / ' + pages : String(items.length);
        count.hidden = !items.length;
        list.replaceChildren();
        if (!items.length) {
            const empty = document.createElement('li');
            empty.className = 'injury-empty';
            empty.textContent = data.hurt ? 'Keine näheren Angaben zum Schaden' : 'Keine Verletzungen erfasst';
            list.append(empty);
        }
        for (const item of items.slice(page * 3, page * 3 + 3)) {
            const row = document.createElement('li');
            const area = document.createElement('span');
            const kind = document.createElement('b');
            area.textContent = areas[item.area] || areas.unknown;
            kind.textContent = item.kind;
            row.append(area, kind);
            list.append(row);
        }
    }
    draw();
    if (pages > 1) injuryTimer = setInterval(() => { page = (page + 1) % pages; draw(); }, 4000);
}

function setCondition(data) {
    const active = data.show && Number.isFinite(data.value);
    $('condition').hidden = !active || !data.detail;
    if ($('condition').hidden && injuryKey) hideInjuries();
    sprintRow.hidden = !active || (!data.dog && settings.showHealth === false);
    dogSprint.hidden = !active || !data.dog;
    if (!active) return;
    if (data.dog && sprintRow.parentNode !== dogSprint) dogSprint.append(sprintRow);
    if (!data.dog && sprintRow.parentNode === dogSprint) humanAnchor.before(sprintRow);
    const energy = percent(data.value);
    const energyText = (data.estimated ? '≈' : '') + energy + '%';
    sprintRow.dataset.phase = data.phase;
    sprintRow.classList.toggle('low', energy <= 20 && data.phase !== 'recover');
    $('stamina-label').textContent = phases[data.phase] || 'AUSDAUER';
    $('stamina-track').setAttribute('aria-valuenow', energy);
    $('stamina-fill').style.width = energy + '%';
    $('stamina-value').textContent = energyText;
    if (!data.detail) return;
    $('condition-kind').textContent = data.dog ? 'ZYVERA  /  HUND' : 'ZYVERA  /  STATUS';
    $('v-health').textContent = fmtPercent(data.health);
    $('v-energy').textContent = energyText;
    setInjuries(data);
    const ready = Number.isFinite(data.points);
    $('v-points').textContent = ready ? data.points + ' / 100' : '–';
    $('v-progress').style.width = percent(data.points) + '%';
    $('v-today').textContent = ready ? data.daily + ' / 6' : '–';
    $('v-bonus').textContent = ready ? '+' + (data.points / 5).toLocaleString('de-DE') + ' %' : '–';
    $('v-lap').textContent = !ready ? 'Trainingsstand wird geladen …' :
        data.points >= 100 ? 'Maximale Fitness erreicht' :
        data.daily >= 6 ? 'Tageslimit erreicht · weiter ab 00:00 UTC' :
        data.metres + ' / 1.000 m  ·  Noch ' + (1000 - data.metres).toLocaleString('de-DE') + ' m bis +2 Punkte';
    $('v-note').textContent = data.estimated ? '≈ Ausdauer aus dem Lauftempo geschätzt' : '';
}

function setArmor(value) {
    const armor = percent(value);

    armorOutline.style.strokeLinecap =
        armor === 0 ? 'butt' : 'round';

    armorOutline.style.strokeDasharray =
        `${armor} 100`;

    if (settings.damageFlash !== false &&
        previousArmor !== null && armor < previousArmor) {
        flash(healthContainer, 'armor-hit');
    }

    previousArmor = armor;
}

/* Hunger und Durst */

function setNeeds(hunger, thirst) {
    hunger = percent(hunger);
    thirst = percent(thirst);

    $('hunger-value').textContent = `${hunger}%`;
    $('thirst-value').textContent = `${thirst}%`;

    $('hunger-fill').style.width = `${hunger}%`;
    $('thirst-fill').style.width = `${thirst}%`;
}

/* Bargeld */

function setCash(value) {
    const cash = Number(value);

    $('cash').textContent = Number.isFinite(cash)
        ? `$ ${moneyFormat.format(cash)}`
        : '$ --';
}

/* Voice System */

function createVoiceBars() {
    const container = $('voice-bars');

    for (let i = 0; i < 5; i++) {
        const bar = document.createElement('div');
        bar.className = 'voice-bar';
        container.appendChild(bar);
    }
}

let radiusTimer;
function displayRadius(data){
    let el=$('zy-radius');
    if(!el){
        el=document.createElement('div');
        el.id='zy-radius';
        hud.append(el);
    }
    const names=['Flüstern','Leise','Normal','Laut','Rufen'];
    el.textContent=(names[data.mode-1]||'Sprachradius')+'  ·  '+data.distance+' m';
    el.hidden=false;
    clearTimeout(radiusTimer);
    radiusTimer=setTimeout(()=>el.hidden=true,3500);
}
function setVoice(range, talking, mode, totalModes, status='ready') {
    const distance = Math.max(0, Number(range) || 0);
    const total = Math.max(1, Number(totalModes) || 3);
    const current = clamp(mode, 0, total);

    const state={offline:'OFFLINE',paused:'PAUSE',channel:'KANAL',range:'INAKTIV'}[status];
    $('voice-status').querySelector('.status-info span').textContent=state||(talking?'SPRICHT':'VOICE');
    $('voice-range').textContent=state?'–':distance+' m';
    if(state&&$('zy-radius'))$('zy-radius').hidden=true;

    $('voice-status').classList.toggle(
        'talking', talking === true
    );

    const voiceColors = [
        '#28ef76',
        '#26d9db',
        '#398bff',
        '#ffad32',
        '#ff354e'
    ];

    const voiceColor =
        voiceColors[current - 1] || '#b47afb';

    $('voice-status').style.setProperty(
        '--voice', voiceColor
    );

    const activeBars = Math.ceil(current / total * 5);

    document.querySelectorAll('.voice-bar')
        .forEach((bar, index) => {
            bar.classList.toggle(
                'active', index < activeBars
            );
        });
}

/* Fahrzeug Drehzahl */

function createRPM() {
    const container = $('rpm-track');

    for (let i = 0; i < 24; i++) {
        const segment = document.createElement('div');

        segment.className = 'rpm-segment';

        const hue = 215 + (i / 23) * 130;

        segment.style.setProperty(
            '--segment-color',
            `hsl(${hue}, 85%, 60%)`
        );

        container.appendChild(segment);
    }
}

function setRPM(value) {
    const rpm = clamp(value, 0, 1);
    const active = Math.round(rpm * 24);

    document.querySelectorAll('.rpm-segment')
        .forEach((segment, index) => {
            segment.classList.toggle(
                'active', index < active
            );
        });
}

/* Fahrzeug Statussymbole */

function setIcon(id, status, pulse = false) {
    const element = $(id);

    element.classList.remove(
        'active', 'inactive', 'warning', 'pulse'
    );

    if (status) {
        element.classList.add(status);
    }

    if (pulse) {
        element.classList.add('pulse');
    }
}

function setVehicle(data) {
    const visible = data.visible === true;

    $('vehicle-hud').hidden = !visible;

    if (!visible) return;

    const speed = Math.max(
        0, Math.round(Number(data.speed) || 0)
    );

    $('speed').textContent =
        String(speed).padStart(3, '0');

    $('vehicle-gear').textContent =
        data.gear ?? 'N';

    const fuel = percent(data.fuel);

    $('fuel-fill').style.width = `${fuel}%`;
    $('fuel-value').textContent = `${fuel}%`;

    setRPM(data.rpm);

    const cruiseActive = data.cruiseActive === true;

    setIcon(
        'vehicle-cruise',
        cruiseActive ? 'active' : ''
    );

    $('cruise-display').hidden = !cruiseActive;

    $('cruise-speed').textContent =
        Math.round(Number(data.cruiseSpeed) || 0)
        + ' km/h';

    setIcon(
        'vehicle-lock',
        data.locked ? 'active' : 'inactive'
    );

    $('lock-shackle').setAttribute(
        'd',
        data.locked
            ? 'M8 10V7a4 4 0 0 1 8 0v3'
            : 'M8 10V7a4 4 0 0 1 8 0'
    );

    setIcon(
        'vehicle-engine',
        data.engine ? 'active' : ''
    );

    setIcon(
        'vehicle-lights',
        data.lights ? 'active' : ''
    );

    const beacon = $('vehicle-beacon');
    const equipped = typeof data.emergencyLights === 'boolean';
    const on = data.emergencyLights === true;
    beacon.hidden = !equipped;
    $('vehicle-hud').classList.toggle('has-beacon', equipped);
    beacon.classList.toggle('active', on);
    beacon.setAttribute('aria-label', on ? 'Blaulicht an' : 'Blaulicht aus');

    $('vehicle-seatbelt').hidden =
        settings.vehicle?.showSeatbelt === false ||
        data.seatbelt === null ||
        data.seatbelt === undefined;

    setIcon(
        'vehicle-seatbelt',
        data.seatbelt ? 'active' : 'warning',
        data.seatbelt === false && speed > 5
    );

}

/* Verbindung zwischen Lua und NUI */

window.addEventListener('message', event => {
    const data = event.data;

    if (!data || typeof data !== 'object') return;

    switch (data.action) {

        case 'voiceRadius': displayRadius(data); break;
        case 'visibility':
            hud.hidden = data.visible !== true;

            if (hud.hidden) {
                previousHealth = null;
                previousArmor = null;
            }
            break;

        case 'duty': {
            const badge = $('duty-badge');
            badge.hidden = data.active !== true;
            badge.textContent = badge.hidden ? '' : (data.text || 'IM DIENST');
            break;
        }

        case 'condition': setCondition(data); break;
        case 'player':
            setHealth(data.health);
            setArmor(data.armor);
            setNeeds(data.hunger, data.thirst);
            setCash(data.cash);

            setVoice(
                data.voiceRange,
                data.talking,
                data.voiceMode,
                data.voiceModes,
                data.voiceStatus
            );
            break;

        // ZY_MAP_ON_FOOT_1
        case 'zyMapPanel':
            $('minimap').hidden = data.visible !== true;
            $('street-name').textContent = data.street || '';
            $('zone-name').textContent = data.zone || '';
            break;

        case 'vehicle':
            setVehicle(data);
            break;

        case 'config':
            settings = data;

            document.querySelector('.brand-name')
                .textContent = data.serverName || 'ZYVERA';

            document.querySelector('.brand-subtitle')
                .textContent = data.serverSubtitle
                || 'ROLEPLAY ENHANCED';

            $('cash-display').hidden =
                data.showCash === false;

            $('health-container').hidden =
                data.showHealth === false &&
                data.showArmor === false;

            document.querySelector('.health-track')
                .hidden = data.showHealth === false;

            document.querySelector('.health-content')
                .hidden = data.showHealth === false;

            document.querySelector('.armor-svg')
                .hidden = data.showArmor === false;

            document.querySelector('.status-item.hunger')
                .hidden = data.showHunger === false;

            document.querySelector('.status-item.thirst')
                .hidden = data.showThirst === false;

            $('voice-status').hidden =
                data.showVoice === false;

            Object.entries(data.colors || {})
                .forEach(([name, value]) => {
                    document.documentElement.style
                        .setProperty('--' + name, value);
                });

            const vehicle = data.vehicle || {};

            $('rpm-track').hidden =
                vehicle.showRPM === false;

            document.querySelector('.fuel-display')
                .hidden = vehicle.showFuel === false;

            $('vehicle-gear').hidden =
                vehicle.showGear === false;

            $('vehicle-lock').hidden =
                vehicle.showLock === false;

            $('vehicle-engine').hidden =
                vehicle.showEngine === false;

            $('vehicle-lights').hidden =
                vehicle.showLights === false;

            document.documentElement.style.setProperty(
                '--armor-duration',
                `${clamp(data.armorAnimation, 0, 5000)}ms`
            );

            document.documentElement.style.setProperty(
                '--health-duration',
                `${clamp(data.healthAnimation, 0, 5000)}ms`
            );
            break;
    }
});

createVoiceBars();
createRPM();

/* ZYVERA_RADAR_STYLE_V3 • Der Filter ist lokal, optional und beim Start aus. */
;(() => {
    'use strict';
    function mount() {
    const hud=document.getElementById('hud');
    const map=hud?.querySelector('#minimap');
    const ring=map?.querySelector('.map-ring');
    if (!ring || ring.dataset.zyveraRadarSkin === '3') return;
    ring.dataset.zyveraRadarSkin='3';
    if (getComputedStyle(ring).position==='static') ring.style.position='relative';

    // Die GPU prüft einen kleinen Kreis innerhalb der Karte auf den üblichen
    // Graustufen-Kontrast. Bei schwarzem oder einfarbigem Bild bleibt das Radar frei.
    // Es gibt weder Pixel-Rücklesung noch Speicherung noch Übertragung von Bildern.
    const vertex = `#version 300 es
    out vec2 uv;
    void main() {
        vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
        uv = vec2(p.x, 1.0 - p.y);
        gl_Position = vec4(p*2.0-1.0,0.0,1.0);
    }`;
    const common = `#version 300 es
    precision highp float;
    uniform sampler2D game;
    uniform vec4 area;
    in vec2 uv;
    out vec4 result;
    float gray(vec3 c) { return dot(c,vec3(.2126,.7152,.0722)); }
    float chroma(vec3 c) { return max(max(c.r,c.g),c.b)-min(min(c.r,c.g),c.b); }
    vec3 sampleAt(vec2 st) { return texture(game,area.xy+st*area.zw).rgb; }
    `;
    const test = common + `
    void main() {
        int neutrals=0, dark=0, light=0;
        for(int y=-4;y<=4;++y) for(int x=-4;x<=4;++x) {
            if(x*x+y*y>16) continue;
            vec3 c=sampleAt(vec2(.5)+vec2(x,y)*.102);
            float l=gray(c);
            if(chroma(c)<.115 && l>.018) {
                ++neutrals;
                if(l<.34) ++dark;
                if(l>.41) ++light;
            }
        }
        bool valid=neutrals>=32 && dark>=7 && light>=2;
        result=vec4(valid ? 1.0 : 0.0,0.,0.,1.);
    }`;
    const grade = common + `
    uniform sampler2D valid;
    uniform vec2 stepUV;
    void main() {
        result=vec4(0.);
        if(texelFetch(valid,ivec2(0),0).r<.5 || length(uv-.5)>.482) return;
        vec3 c=sampleAt(uv);
        float a=(1.-smoothstep(.043,.16,chroma(c)));
        float l=gray(c);
        // GPS, Blips, heller Pfeil und die schwarze Kontur bleiben durchlässig.
        a*=smoothstep(.018,.09,l)*(1.-smoothstep(.76,.92,l));
        if(a<.006) return;
        vec2 hx=vec2(stepUV.x,0.), hy=vec2(0.,stepUV.y);
        float mean=gray((sampleAt(uv-hx)+sampleAt(uv+hx)+sampleAt(uv-hy)+sampleAt(uv+hy))*.25);
        float v=clamp(l+clamp(.72*(l-mean),-.075,.075),0.,1.);
        vec3 land=mix(vec3(.045,.074,.125),vec3(.22,.29,.39),smoothstep(.105,.32,v));
        vec3 roads=mix(vec3(.57,.615,.69),vec3(.92,.948,.996),smoothstep(.36,.79,v));
        vec3 color=mix(land,roads,smoothstep(.285,.48,v));
        // Feine, helle Begrenzung auf der Straßenseite von Kanten.
        color+=.055*smoothstep(.032,.15,l-mean)*smoothstep(.39,.61,l);
        a*=.80;
        result=vec4(min(color,vec3(1.))*a,a);
    }`;

    function startGPU(canvas) {
        const gl = canvas.getContext('webgl2',{alpha:true,antialias:false,depth:false,
            stencil:false,premultipliedAlpha:true,preserveDrawingBuffer:false});
        if (!gl) throw Error('WebGL 2 fehlt');
        function program(src) {
            const p=gl.createProgram();
            for (const [type,data] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,src]]) {
                const s=gl.createShader(type);
                gl.shaderSource(s,data);
                gl.compileShader(s);
                if (!gl.getShaderParameter(s,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(s));
                gl.attachShader(p,s);
                gl.deleteShader(s);
            }
            gl.linkProgram(p);
            if (!gl.getProgramParameter(p,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p));
            const loc=k=>gl.getUniformLocation(p,k);
            gl.useProgram(p);
            gl.uniform1i(loc('game'),0);
            if (src===grade) gl.uniform1i(loc('valid'),1);
            return {p,area:loc('area'),step:loc('stepUV')};
        }
        const probe=program(test), shade=program(grade);
        const t=gl.TEXTURE_2D;
        const bind=(unit,texture)=>{
            gl.activeTexture(gl.TEXTURE0+unit);
            gl.bindTexture(t,texture);
        };
        function texture(unit) {
            const tex=gl.createTexture();
            bind(unit,tex);
            gl.texImage2D(t,0,gl.RGBA,1,1,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
            gl.texParameteri(t,gl.TEXTURE_MIN_FILTER,gl.NEAREST);
            gl.texParameteri(t,gl.TEXTURE_MAG_FILTER,gl.NEAREST);
            gl.texParameteri(t,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);
            gl.texParameteri(t,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
            return tex;
        }
        const mask=texture(1);
        const target=gl.createFramebuffer();
        gl.bindFramebuffer(gl.FRAMEBUFFER,target);
        gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,t,mask,0);
        if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)
            throw Error('Prüfpuffer fehlt');
        gl.bindFramebuffer(gl.FRAMEBUFFER,null);
        const game=texture(0);
        // Gemeinsame Cfx-Spieltextur, nur innerhalb des Radarbereichs abgetastet.
        gl.texParameterf(t,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
        gl.texParameterf(t,gl.TEXTURE_WRAP_T,gl.MIRRORED_REPEAT);
        gl.texParameterf(t,gl.TEXTURE_WRAP_T,gl.REPEAT);
        gl.texParameterf(t,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
        if (gl.getError()!==gl.NO_ERROR) throw Error('Spieltextur nicht verfügbar');
        return {
            draw(v) {
                if (gl.isContextLost()) throw Error('GPU-Kontext verloren');
                const w=Math.min(1024,Math.max(1,Math.round(v.width*v.sw)));
                const h=Math.min(1024,Math.max(1,Math.round(v.height*v.sh)));
                if(canvas.width!==w) canvas.width=w;
                if(canvas.height!==h) canvas.height=h;
                const area=[v.left,v.top,v.width,v.height];
                gl.bindFramebuffer(gl.FRAMEBUFFER,target);
                bind(1,null);
                gl.useProgram(probe.p);
                gl.uniform4fv(probe.area,area);
                gl.viewport(0,0,1,1);
                gl.drawArrays(gl.TRIANGLES,0,3);
                gl.bindFramebuffer(gl.FRAMEBUFFER,null);
                bind(1,mask);
                gl.useProgram(shade.p);
                gl.uniform4fv(shade.area,area);
                gl.uniform2f(shade.step,1/w,1/h);
                gl.viewport(0,0,w,h);
                gl.drawArrays(gl.TRIANGLES,0,3);
            },
            release() {
                gl.deleteTexture(game);
                gl.deleteTexture(mask);
                gl.deleteFramebuffer(target);
                gl.deleteProgram(probe.p);
                gl.deleteProgram(shade.p);
                gl.getExtension('WEBGL_lose_context')?.loseContext();
            }
        };
    }

    let running=false, blocked=false, viewportHidden=false, failed=false, frame=0, timer=0, gpu, canvas;
    let sw=0, sh=0;
    let visible=true;
    const active=()=>running && !failed && !blocked && !viewportHidden && !hud.hidden && !map.hidden && !document.hidden && visible;
    function dispose() {
        clearTimeout(timer);
        timer=0;
        cancelAnimationFrame(frame);
        frame=0;
        if (gpu) gpu.release();
        canvas?.remove();
        gpu=canvas=null;
    }
    function paint() {
        frame=0;
        if (!active()) return sync();
        try {
            if (!gpu) {
                if(typeof GetParentResourceName!=='function') throw Error('Kein FiveM-Client');
                canvas=document.createElement('canvas');
                canvas.className='zm-filter';
                gpu=startGPU(canvas);
                ring.prepend(canvas);
                console.info('[ZYVERA] Lokaler Kartenfilter aktiv. Bei Bildfehlern in F8: zymap aus');
            }
            // Nur den vorhandenen Innenkreis messen. Das HUD bleibt für Maße und Position zuständig.
            const r=canvas.getBoundingClientRect();
            const w=innerWidth, h=innerHeight;
            if (r.width>0 && r.height>0 && w>0 && h>0 && r.left>=0 && r.top>=0 &&
                r.right<=w+0.5 && r.bottom<=h+0.5 && r.width<w*.36 && r.height<h*.30) {
                gpu.draw({left:r.left/w,top:r.top/h,width:r.width/w,height:r.height/h,sw:sw||w,sh:sh||h});
                canvas.style.visibility='visible';
            } else {
                canvas.style.visibility='hidden';
            }

            frame=requestAnimationFrame(paint);
        } catch(e) {
            failed=true;
            console.warn('[ZYVERA] Der Filter ist nicht verfügbar. Das native Radar bleibt aktiv.',String(e));
            dispose();
        }
    }
    function sync() {
        if (active()) {
            clearTimeout(timer);
            timer=0;
            if (!frame) frame=requestAnimationFrame(paint);
        } else {
            if (canvas) canvas.style.visibility='hidden';
            cancelAnimationFrame(frame);
            frame=0;
            if (!running || failed) dispose();
            else if (gpu && !timer) timer=setTimeout(dispose,900);
        }
    }
    function refreshVisibility() {
        visible=!running || [hud,map,ring].every(node=>{
            const style=getComputedStyle(node);
            return !node.hidden && style.display!=='none' && style.visibility!=='hidden';
        });
        sync();
    }
    const observer=new MutationObserver(refreshVisibility);
    [map,hud,ring,document.documentElement].forEach(el=>observer.observe(el,
        {attributes:true,attributeFilter:['hidden','class','style']}));
    document.addEventListener('visibilitychange',refreshVisibility);
    window.addEventListener('pagehide',dispose);
    window.addEventListener('message',({data:v})=>{
        if (!v) return;
        if (v.action==='zyveraRadarFilter') {
            running=v.enabled===true;
            blocked=v.hidden===true;
            sw=Number.isFinite(v.sw) && v.sw>0 ? v.sw : 0;
            sh=Number.isFinite(v.sh) && v.sh>0 ? v.sh : 0;
            if (!running) failed=false;
        } else if (v.action==='zyveraViewport') {
            viewportHidden=v.hideFrame===true;
        } else if (v.action==='zyveraMapHidden') {
            viewportHidden=v.active===true;
        } else return;
        refreshVisibility();
    });
    }
    if (document.readyState==='loading') document.addEventListener('DOMContentLoaded',mount,{once:true});
    else mount();
})();

// ZY_HUD_LAYOUT_5
;(() => {
    const root = document.documentElement.style;
    window.addEventListener('message', ({data}) => {
        if (data?.action !== 'zyHudLayout5') return;
        const {right,header,top,diameter} = data;
        if (![right,header,top,diameter].every(n => Number.isFinite(n) && n > 0 && n < 1)) return;
        const hudEdge = Number.isFinite(data.hudRight) ? data.hudRight : right;
        root.setProperty('--zy-edge', hudEdge * 100 + 'vw');
        root.setProperty('--zy-map-edge', right * 100 + 'vw'); // ZY_MAP_1980_X
        root.setProperty('--zy-header', header * 100 + 'vh');
        root.setProperty('--zy-map-top', top * 100 + 'vh');
        root.setProperty('--zy-diameter', diameter * 100 + 'vh');
    });
    if (typeof GetParentResourceName === 'function') {
        fetch('https://' + GetParentResourceName() + '/zyHudLayoutReady5', {
            method: 'POST', headers: {'Content-Type':'application/json'}, body: '{}'
        }).catch(() => {});
    }
})();

// ZY_HUD_VIEWPORT_6
;(() => {
    if (typeof GetParentResourceName !== 'function') return;
    let timer;
    async function sync(attempt = 0) {
        try {
            const response = await fetch('https://' + GetParentResourceName() + '/zyHudSync6', {
                method: 'POST', headers: {'Content-Type': 'application/json'}, body: '{}'
            });
            if (!response.ok || !(await response.json()).ok) throw new Error('HUD sync');
        } catch (error) {
            if (attempt < 3) timer = setTimeout(() => sync(attempt + 1), 500);
            else console.warn('[Zyvera HUD] Synchronisierung fehlgeschlagen', error);
        }
    }
    window.addEventListener('resize', () => {
        clearTimeout(timer);
        timer = setTimeout(() => sync(), 250);
    });
    sync();
})();
