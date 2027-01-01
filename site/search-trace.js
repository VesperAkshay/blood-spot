// Benchmark replay from README.md. The particle density illustrates narrowing,
// not individual files. No connection to the user's drive or the desktop app.
(() => {
  const figure = document.querySelector('.search-trace');
  const canvas = figure.querySelector('canvas');
  const ctx = canvas.getContext('2d');
  if (!ctx) return;
  const play = figure.querySelector('.trace-play');
  const slider = figure.querySelector('input');
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  const searchStages = [
    ['e', '≈819k', '34.3', 'Full scan', 'A single letter matches most of the index. Only 50,000 names fit in the cache.'],
    ['ex', '≈77k', '9.8', 'Full scan', 'Adding x rules out most names. The list is still too long to cache.'],
    ['exp', '≈7.5k', '7.2', 'Matches saved', 'The list now fits in the cache. The next letter only needs to be checked against these names.'],
    ['expl', '459', '1.09', 'Cached search', 'Blood Spot searches the previous matches. Explorer moves ahead of expand.exe in the ranked results.'],
    ['explo', '264', '0.19', 'Cached search', 'Only 459 names need another look. The engine finds 264 matches in 0.19 ms in this benchmark.'],
    ['explorer', '206', '0.41', 'Top result', 'Of the 206 matches, C:\\Windows\\explorer.exe ranks first.']
  ];

  // Print shaded solids into a reusable halftone plate. Luminance controls
  // dot area so the disk platters and curved lens read even at small sizes.
  const W = 1080, H = 320, TAU = 2 * Math.PI;
  const source = document.createElement('canvas');
  source.width = W;
  source.height = H;
  const pen = source.getContext('2d', {willReadFrequently:true});
  const palette = getComputedStyle(figure);
  const disk = palette.getPropertyValue('--disk').trim();
  const folder = palette.getPropertyValue('--folder').trim();
  const lens = palette.getPropertyValue('--lens').trim();
  const white = '#f4efe8';
  const dark = '#131418';
  function ramp(x,y,x2,y2,...colors) {
    const fill = pen.createLinearGradient(x,y,x2,y2);
    colors.forEach((color,i) => fill.addColorStop(i/(colors.length-1),color));
    return fill;
  }
  function ellipse(x,y,rx,ry,fill,stroke) {
    pen.beginPath();
    pen.ellipse(x,y,rx,ry,0,0,TAU);
    pen.fillStyle = fill;
    pen.fill();
    if (stroke) { pen.strokeStyle = stroke; pen.stroke(); }
  }
  function poly(coords,fill,stroke) {
    pen.beginPath();
    for(let i=0;i<coords.length;i+=2) pen.lineTo(coords[i],coords[i+1]);
    pen.closePath();
    pen.fillStyle=fill;
    pen.fill();
    if (stroke) {pen.strokeStyle=stroke; pen.stroke();}
  }
  function searchPlate() {
    pen.lineWidth=2;
    const steel = ramp(48,0,228,0,'#666',white,'#777','#343434','#555','#ccc','#393939');
    for (let y=223;y>=79;y-=36) {
      ellipse(138,y+20,92,27,steel,white);
      pen.fillStyle=steel;
      pen.fillRect(46,y,184,20);
      ellipse(138,y,92,27,ramp(48,y-12,210,y+16,white,'#868686','#444',white),white);
      ellipse(138,y,35,11,dark,white);
      ellipse(138,y,19,6,'#bbb');
    }

    // Two machined rings form an open search aperture.
    for (const x of [494,580]) {
      for(let d=24;d>=0;d-=2) {
        const metal = ramp(x,38,x+20,275,white,'#535353','#222',white,'#444');
        pen.beginPath();
        pen.ellipse(x+d,160,54,126,0,0,TAU);
        pen.ellipse(x+d,160,43,103,0,0,TAU);
        pen.fillStyle=d===0 ? white : metal;
        pen.fill('evenodd');
      }
      ellipse(x,160,42,102,'rgba(0,0,0,.33)','#aaa');
    }

    // Upright file with folded corner, in a partly open folder.
    poly([828,93,835,75,897,75,912,94,1030,94,1015,252,838,252], '#737373',white);
    poly([870,50,961,50,1000,88,1000,218,870,218],ramp(860,42,1005,220,white,'#b3b3b3','#515151'),white);
    poly([961,50,961,88,1000,88],'#555',white);
    pen.fillStyle='#202020';
    pen.fillRect(888,100,86,5);
    pen.fillRect(888,115,57,5);
    poly([807,145,881,145,899,132,1027,132,1012,254,834,254],ramp(814,126,902,279,white,'#aaa','#333','#222'),white);
    pen.lineWidth=9;
    pen.strokeStyle=dark;
    pen.beginPath();
    pen.arc(911,183,24,0,TAU);
    pen.moveTo(928,201);
    pen.lineTo(950,223);
    pen.stroke();
  }

  // Loose sheets, a change journal on a spool and a rack of index entries.
  function journalPlate() {
    for (let n=2;n>=0;n--) {
      pen.save();
      pen.translate(126,166);
      pen.rotate(.15-n*.24);
      poly([-67,-100,22,-100,67,-54,67,100,-67,100], ramp(-62,-98,65,90,white,'#777','#252525'),white);
      poly([22,-100,22,-54,67,-54],'#333',white);
      pen.fillStyle=dark;
      for(let i=0;i<5;i++) pen.fillRect(-45,-25+i*17,i%2?59:87,6);
      pen.restore();
    }
    for(let n=0;n<2;n++) {
      const y=64+n*190;
      pen.fillStyle=ramp(0,y-18,0,y+18,'#444',white,'#555','#111');
      pen.fillRect(445,y-18,190,36);
      ellipse(445,y,9,18,'#333',white);
      ellipse(635,y,9,18,'#bbb',white);
      if(!n) {
        pen.fillStyle=ramp(0,64,0,254,'#bbb','#222','#111','#111','#333','#bbb');
        pen.fillRect(464,64,152,190);
      }
    }
    for(let i=0;i<4;i++){
      const y=61+i*52;
      poly([830,y,848,y-12,1044,y-12,1026,y], '#999',white);
      poly([1026,y,1044,y-12,1044,y+31,1026,y+43],'#333',white);
      poly([830,y,1026,y,1026,y+43,830,y+43],ramp(830,y,1026,y+10,white,'#555','#222','#777'),white);
      pen.fillStyle=dark;
      pen.fillRect(847,y+14,116,14);
      ellipse(1003,y+21,9,9,dark,white);
    }
  }

  // The small search window and the elevated indexer sit on opposite
  // sides of the shield. Only the three documented requests cross it.
  function pipePlate() {
    poly([90,257,108,220,173,220,190,257],ramp(0,220,0,257,'#222',white),white);
    poly([62,261,90,250,190,250,218,261,218,268,62,268],'#777',white);
    poly([29,65,252,65,252,230,29,230],ramp(31,65,224,241,white,'#444','#aaa'),white);
    pen.fillStyle=dark;
    pen.fillRect(40,77,201,131);
    pen.fillStyle='#666';
    pen.fillRect(55,97,170,23);
    for(let i=0;i<3;i++) pen.fillRect(83,135+i*22,130-i*19,6);
    for(let i=0;i<4;i++) {
      const k=1-i*.085;
      pen.save();
      pen.translate(540,152);
      pen.scale(k,k);
      pen.beginPath();
      pen.moveTo(0,-122);
      pen.quadraticCurveTo(38,-89,106,-79);
      pen.bezierCurveTo(104,23,95,76,0,134);
      pen.bezierCurveTo(-95,76,-104,23,-106,-79);
      pen.quadraticCurveTo(-38,-89,0,-122);
      pen.fillStyle=i%2? ramp(-101,-96,110,62,'#aaa','#222','#444','#111'):white;
      pen.fill();
      pen.restore();
    }
    ellipse(540,133,27,27,dark,white);
    poly([531,148,549,148,558,201,522,201],dark,white);
    // A hard disk platter and its actuator arm.
    poly([835,42,1024,42,1024,278,835,278],ramp(835,40,1024,278,white,'#444','#bbb','#333'),white);
    ellipse(929,138,87,87,dark,white);
    ellipse(929,138,79,79,ramp(849,73,994,195,'#222',white,'#555','#bbb','#222'),white);
    for(const r of [67,59,28,16]) ellipse(929,138,r,r,'transparent',dark);
    ellipse(929,138,19,19,'#333',white);
    poly([876,252,901,239,975,159,889,212,867,219],'#999',white);
    ellipse(883,235,21,21,dark,white);
    ellipse(883,235,10,10,'#999');
  }

  function buildPlate() {
    pen.clearRect(0,0,W,H);
    pen.save();
    pen.lineWidth=2;
    scene.plate();
    pen.restore();
    const pixels=pen.getImageData(0,0,W,H).data;
    pen.clearRect(0,0,W,H);
    const pitch=2.7;
    const tint = pen.createLinearGradient(0,0,W,0);
    for (const [stop, color] of [[0,disk],[.18,'#bbfff0'],[.27,disk],[.43,lens],
      [.52,'#ffad9f'],[.62,lens],[.78,folder],[.93,'#ffe1a0'],[1,folder]]) {
      tint.addColorStop(stop, color);
    }
    pen.fillStyle=tint;
    pen.beginPath();
    for(let row=0;row*pitch<H;row++) {
      const y=row*pitch;
      for(let x=(row%2)*pitch/2;x<W;x+=pitch) {
        const i=4*(Math.floor(y)*W+Math.floor(x));
        const radius=1.57*Math.sqrt(pixels[i]*pixels[i+3])/255;
        if(radius<.14) continue;
        pen.moveTo(x+radius,y);
        pen.arc(x,y,radius,0,TAU);
      }
    }
    pen.fill();
  }

  let seed=128;
  const random=()=> (seed=seed*16807%2147483647)/2147483647;
  const stream=Array.from({length:260},()=>({
    offset: random(), speed: .18+.16*random(), lane: random()*2-1,
    size: 1+random()*2, phase: random()*TAU, length: 5+22*random(),
    red: random()<.35, strength: random()
  }));
  let index=0, phase=0, tick=0, prev=0, raf=0, visible=false;
  let playing=!motion.matches;
  const duration=4000;
  const scenes = [
    {
      headings: ['Query','Matches','Search time'],
      labels: i => ['NTFS index', i<2?'Scan':i===2?'Store matches':'Filter cache', i<3?'expand.exe':'explorer.exe'],
      stages: searchStages.map(([q,count,ms,...rest])=>[q,count,ms+' ms',...rest]),
      plate: searchPlate, animate: drawSearch
    },
    {
      headings: ['Change','File','Index'],
      labels: () => ['File system','USN journal','Index'],
      stages: [
        ['Create','draft.txt','Added','New file','Save draft.txt and NTFS records the change. Blood Spot reads the journal and adds the name to its index.'],
        ['Rename','notes.txt','Updated','Same file, new name','Rename draft.txt to notes.txt. The indexer follows the file ID and replaces the old name.'],
        ['Delete','notes.txt','Removed','Removed from search','Delete notes.txt and the next journal update removes it from results. The indexer only reads changes.']
      ],
      plate: journalPlate, animate: drawJournal
    },
    {
      headings: ['Request','Opcode','Response'],
      labels: () => ['Search UI','User pipe','Indexer'],
      stages: [
        ['Status','01','Ready?','Check readiness','The search window asks whether the index is ready. Only your Windows account can connect to this pipe.'],
        ['Search','02','Matches','Search by name','The indexer returns matching paths. The search window opens files with your usual permissions.'],
        ['Recent','03','Recents','Empty query','Clear the bar to request recent files. The indexer accepts only these three requests.']
      ],
      plate: pipePlate, animate: drawPipe
    }
  ];
  const buttons = figure.querySelectorAll('.trace-scenes button');
  const readouts = figure.querySelectorAll('.trace-readout span');
  const labels = figure.querySelectorAll('.trace-labels span');
  let scene=scenes[0];
  let dragging=false;
  function label() {
    const stage=scene.stages[index];
    const names=scene.labels(index);
    readouts.forEach((cell,i)=>{
      cell.firstChild.nodeValue=scene.headings[i]+' ';
      cell.querySelector('strong').textContent=stage[i];
      labels[i].textContent=names[i];
    });
    figure.querySelector('figcaption strong').textContent=stage[3];
    figure.querySelector('figcaption span').textContent=stage[4];
    slider.max=scene.stages.length-1;
    slider.value=index;
    slider.setAttribute('aria-valuetext',scene.headings.map((h,i)=>h+' '+stage[i]).join(', '));
    figure.style.setProperty('--progress',index*100/(scene.stages.length-1)+'%');
  }
  function draw() {
    ctx.clearRect(0,0,W,H);
    ctx.drawImage(source,0,0);
    ctx.save();
    scene.animate();
    ctx.restore();
  }
  function drawSearch() {
    ctx.lineWidth=1.6;
    const pulse=.5+.5*Math.sin(phase*3);
    ctx.fillStyle=lens;
    for(let j=0;j<5;j++) ctx.fillRect(103,116+j*36,6,3);
    // Particle paths contract through the lens. Fewer survive each stage.
    const density=[1,.77,.57,.39,.28,.19][index];
    for(const p of stream) {
      const t=(phase*p.speed+p.offset)%1;
      if(t>.49 && p.strength>density) continue;
      const x=213+626*t;
      const aperture=Math.exp(-Math.pow((t-.52)*6,2));
      const y=160+p.lane*(94-72*aperture)*(t>.5 ? .6+.4*density:1)
        +Math.sin(p.phase+t*10+phase)*7;
      const slope=(t-.52)*aperture*p.lane*8;
      const color=p.red?lens:(t<.5?disk:folder);
      ctx.globalAlpha=(.44+.55*p.strength)*Math.min(1,t*13,(1-t)*14);
      ctx.strokeStyle=color;
      ctx.fillStyle=color;
      ctx.beginPath();
      ctx.moveTo(x-p.length,y-p.length*slope);
      ctx.lineTo(x,y);
      ctx.stroke();
      ctx.fillRect(x,y,p.size,p.size);
    }
    ctx.globalAlpha=1;
    ctx.strokeStyle=lens;
    ctx.lineWidth=2;
    ctx.beginPath();
    ctx.ellipse(543,160,35+5*pulse,94,0,0,TAU);
    ctx.stroke();
    ctx.lineWidth=1.6;
    const head=phase*.55%1;
    ctx.beginPath();
    ctx.moveTo(203,214);
    ctx.bezierCurveTo(334,67,400,160,535,160);
    ctx.bezierCurveTo(658,160,727,249,843,184);
    ctx.stroke();
    ctx.setLineDash([22,1300]);
    ctx.lineDashOffset=-head*690;
    ctx.strokeStyle=white;
    ctx.lineWidth=3;
    ctx.stroke();
    ctx.lineWidth=1.6;
    ctx.setLineDash([]);
  }
  function drawJournal() {
    // Scroll the journal between its rollers and illuminate the changed row.
    for(let i=0;i<8;i++) {
      const y=(i*20+phase*44)%160;
      ctx.globalAlpha=Math.min(1,y/18,(160-y)/18);
      ctx.fillStyle=lens;
      ctx.fillRect(480,77+y,8,8);
      ctx.fillStyle=white;
      ctx.fillRect(500,79+y,42+(i*23)%56,3);
    }
    const target=82+index*52;
    ctx.globalAlpha=1;
    ctx.fillStyle=folder;
    ctx.fillRect(852,target-3,[53,93,0][index],6);
    for(let i=0;i<4;i++) {
      ctx.fillStyle=i===index?lens:folder;
      ctx.beginPath();
      ctx.arc(1003,82+52*i,i===index?6:3,0,TAU);
      ctx.fill();
    }
    for(const p of stream) {
      const t=(phase*p.speed*1.65+p.offset)%1;
      const first=p.strength<.5;
      const x=first?205+251*t:623+208*t;
      const y=first?168-38*Math.sin(t*Math.PI)+p.lane*46*(1-t)
        :160+(target-160)*t+p.lane*29*Math.sin(t*Math.PI);
      ctx.globalAlpha=Math.min(1,12*t,12-12*t)*(.5+.45*Math.cos(p.phase));
      ctx.fillStyle=p.red?lens:first?disk:folder;
      ctx.fillRect(x,y,p.size*2,p.size*2);
    }
    ctx.globalAlpha=1;
    ctx.fillStyle=disk;
    ctx.font='bold 42px monospace';
    ctx.fillText(['+','↔','−'][index],203,115+5*Math.sin(phase*3));
  }

  function drawPipe() {
    const t=phase*.46%1;
    const row=138+index*22;
    ctx.fillStyle=disk;
    ctx.fillRect(59,row-6,12,12);
    ctx.fillRect(69,104,33+index*32,7);
    // Request and reply travel in opposite directions around the shield.
    for(const side of [0,1]) {
      const color=side?folder:disk;
      const y=side?214:105;
      const path=new Path2D();
      if(!side) {
        path.moveTo(252,row);
        path.bezierCurveTo(326,row,324,y,431,y);
        path.moveTo(648,y);
        path.lineTo(832,y);
      } else {
        path.moveTo(832,y);
        path.lineTo(633,y);
        path.moveTo(447,y);
        path.bezierCurveTo(351,y,318,190,252,190);
      }
      ctx.lineWidth=2;
      ctx.strokeStyle=color;
      ctx.setLineDash([3,7]);
      ctx.lineDashOffset=-phase*29;
      ctx.stroke(path);
      const progress=(t*2-side);
      if(progress>=0 && progress<1) {
        ctx.lineWidth=7;
        ctx.setLineDash([36,800]);
        ctx.lineDashOffset=36-445*progress;
        ctx.strokeStyle=white;
        ctx.stroke(path);
        ctx.setLineDash([]);
        ctx.strokeStyle=lens;
        ctx.globalAlpha=Math.pow(Math.sin(progress*Math.PI),5);
        ctx.lineWidth=3;
        ctx.beginPath();
        ctx.arc(540,151,38+progress*51,0,TAU);
        ctx.stroke();
        ctx.globalAlpha=1;
      }
      ctx.setLineDash([]);
    }
    ctx.lineWidth=3;
    ctx.strokeStyle=folder;
    ctx.beginPath();
    ctx.arc(929,138,70,phase*4,phase*4+1.7);
    ctx.stroke();
  }

  function loop(now) {
    const dt=prev ? Math.min(80,now-prev) : 0;
    prev=now;
    phase+=dt/1000;
    if (!dragging) tick+=dt;
    if(tick>=duration) {
      index=(index+1)%scene.stages.length;
      tick-=duration;
      label();
    }
    draw();
    raf=requestAnimationFrame(loop);
  }
  function sync() {
    cancelAnimationFrame(raf);
    prev=0;
    play.textContent=playing?'Ⅱ':'▶';
    play.setAttribute('aria-label',playing?'Pause illustration':'Play illustration');
    draw();
    if(visible && !document.hidden && playing) raf=requestAnimationFrame(loop);
  }
  function selectStage(next) {
    index=next;
    tick=0;
    label();
    if (!playing) draw();
  }
  buttons.forEach((button,i)=>button.addEventListener('click',()=>{
    if(scene===scenes[i]) return;
    scene=scenes[i];
    buttons.forEach(b=>b.setAttribute('aria-pressed',String(b===button)));
    buildPlate();
    selectStage(0);
  }));
  slider.addEventListener('input',()=>selectStage(slider.valueAsNumber));
  // Hold only the auto-advance timer. The drawing clock keeps running.
  for (const control of [canvas, slider]) {
    control.addEventListener('pointerdown',event=>{
      if(!event.isPrimary || event.button!==0) return;
      dragging=true;
      tick=0;
      control.setPointerCapture(event.pointerId);
    });
    control.addEventListener('lostpointercapture',()=>{ dragging=false; });
  }
  figure.querySelectorAll('[data-step]').forEach(button=>{
    button.addEventListener('click',()=>{
      selectStage((index + Number(button.dataset.step) + scene.stages.length) % scene.stages.length);
    });
  });

  // The entire illustrated area scrubs through the same values as the range.
  function scrub(event) {
    const bounds=canvas.getBoundingClientRect();
    const fraction=Math.max(0,Math.min(1,(event.clientX-bounds.left)/bounds.width));
    selectStage(Math.round(fraction*(scene.stages.length-1)));
  }
  canvas.addEventListener('pointerdown',event=>{
    if(!event.isPrimary || event.button!==0) return;
    event.preventDefault();
    slider.focus({preventScroll:true});
    scrub(event);
  });
  canvas.addEventListener('pointermove',event=>{
    if(canvas.hasPointerCapture(event.pointerId)) scrub(event);
  });
  play.addEventListener('click',()=>{playing=!playing;sync();});
  motion.addEventListener('change',()=>{playing=!motion.matches;sync();});
  document.addEventListener('visibilitychange',sync);
  new IntersectionObserver(([entry])=>{
    visible=entry.isIntersecting;
    sync();
  }).observe(figure);
  buildPlate();
  label();
  figure.hidden=false;
  sync();
})();
