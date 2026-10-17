// node build-prison.mjs <three-package-directory> <output-directory> [--blockout]
import {mkdir,writeFile} from 'node:fs/promises';
import {pathToFileURL} from 'node:url';
import path from 'node:path';
const [threePath,out,...flags]=process.argv.slice(2);
const T=await import(pathToFileURL(path.join(threePath,'build/three.module.js')));
const {mergeGeometries}=await import(pathToFileURL(path.join(threePath,'examples/jsm/utils/BufferGeometryUtils.js')));
const {GLTFExporter}=await import(pathToFileURL(path.join(threePath,'examples/jsm/exporters/GLTFExporter.js')));
globalThis.FileReader=class {
  readAsArrayBuffer(b){b.arrayBuffer().then(r=>{this.result=r;this.onloadend?.();});}
  readAsDataURL(b){b.arrayBuffer().then(r=>{this.result=`data:${b.type};base64,${Buffer.from(r).toString('base64')}`;this.onloadend?.();});}
};
const blockout=flags.includes('--blockout');
const gateHall=flags.includes('--gate-hall');
// --forest-walls: room 1 without its slate paving (the game lays the forest-prison flagstone floor) and the gate wall's stone, the two low walls, the five piers and the cell wall's
// stone (their stone comes from the forest-prison wall section, gate arch, low wall, corner pillar, short pillar and cell-arch wall, placed by the game: CellBlockBlockout). The random stream is drawn as before, so all else stays the same.
const forestWalls=flags.includes('--forest-walls')&&!gateHall;
const world=new T.Group();
let seed=4267;
function rand(a=0,b=1){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return a+(b-a)*seed/4294967296;}
const mat=(color,extra={})=>new T.MeshStandardMaterial({color,roughness:.9,flatShading:true,...extra});
const stone=['#666e68','#777e71','#8a8a77','#575f5d','#99947b'].map(c=>mat(c));
const dark=mat('#354143'),black=mat('#171f23'),iron=mat('#303b40'),ironEdge=mat('#526064');
const wood=mat('#66503a'),woodEdge=mat('#8a704a'),moss=mat('#59694a');
const orange=mat('#ffa042',{emissive:'#ff6f20',emissiveIntensity:1.8});
const cream=mat('#ffe3a0',{emissive:'#ffc864',emissiveIntensity:2.5});
const animated=[],torchPositions=[[-2.25,2.35,-6.87],[2.25,2.35,-6.87],[-6.90,2.1,-.85],[-6.90,2.1,4.45],[-10.6,2.2,.38]];
if(gateHall){torchPositions.pop();torchPositions.push([-2.25,2.35,6.87],[2.25,2.35,6.87]);}
const boxes=[[-6.55,3.70,1.5,1.35],[5.4,-6.6,1.3,1.5],[-6.25,-6.45,1.7,1.25],[4.95,5.50,1.85,1.10]];
function mesh(g,m,p=world){const o=new T.Mesh(g,m);p.add(o);return o;}
const cache=new Map();
function bevel(w,h,d){
  const key=[w,h,d].join('/');if(cache.has(key))return cache.get(key);
  const b=Math.min(.06,w/5,h/5,d/5),s=new T.Shape();
  s.moveTo(-w/2+b,-h/2+b);s.lineTo(w/2-b,-h/2+b);s.lineTo(w/2-b,h/2-b);s.lineTo(-w/2+b,h/2-b);s.closePath();
  const g=new T.ExtrudeGeometry(s,{depth:d-2*b,bevelEnabled:true,bevelSegments:1,steps:1,bevelSize:b,bevelThickness:b,curveSegments:1});g.translate(0,0,-d/2+b);cache.set(key,g);return g;
}
function block(x,y,z,w,h,d,m=stone[1],rot=0,p=world){const o=mesh(blockout?new T.BoxGeometry(w,h,d):bevel(w,h,d),m,p);o.position.set(x,y,z);o.rotation.y=rot;return o;}
function beam(a,b,r,m=iron,p=world,r2=r){const v=new T.Vector3(...a),w=new T.Vector3(...b),delta=w.clone().sub(v);const o=mesh(new T.CylinderGeometry(r2,r,delta.length(),6),m,p);o.position.copy(v.add(w).multiplyScalar(.5));o.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),delta.normalize());return o;}
function ring(x,y,z,r,t,m=iron,p=world){const o=mesh(new T.TorusGeometry(r,t,4,12),m,p);o.position.set(x,y,z);o.rotation.x=-Math.PI/2;return o;}
function wallGroup(west=false){const g=new T.Group();world.add(g);if(west)g.rotation.y=Math.PI/2;return g;}
const north=wallGroup(),west=wallGroup(true);
const south=gateHall?wallGroup():null;if(south)south.rotation.y=Math.PI;
// Full footprint stays square, with low walls on the two faces toward the camera.
block(0,-.66,0,16.5,1.15,16.5,dark);
block(0,-.10,0,16.2,.20,16.2,stone[0]);
if(blockout){
  block(0,1.9,-7.75,16.1,3.8,.7,stone[0]);
  block(-7.75,1.9,0,.7,3.8,16.1,stone[0]);
  block(0,.5,7.75,16.1,1,.7,stone[2]);block(7.75,.5,0,.7,1,16.1,stone[2]);
  block(0,1.7,-7.30,3.0,3.4,.30,black);
  if(gateHall)block(0,1.7,7.30,3.0,3.4,.30,black);
  else for(const z of [-3.4,2.25])block(-7.3,1.4,z,.30,2.8,2.4,black);
  for(const [x,z,w,d] of boxes)block(x+w/2,.5,z+d/2,w,1,d,wood);
}else{
  // Slate paving: a restrained checker of material tones with consistently readable seams.
  for(let row=0;row<15;row++)for(let col=0;col<15;col++){
    const m=stone[Math.floor(rand(0,4))],turn=rand(-.015,.015);
    if(!forestWalls)block(-7+col, -.06, -7+row, .94,.14,.94,m,turn);  // (--forest-walls: the flagstone floor texture)
  }
  for(let i=0;i<32;i++){
    const v=-7.75+i*.5;
    block(v,-.64,8.15,.46,.89,.19,stone[i%4]);block(8.15,-.64,v,.19,.89,.46,stone[(i+2)%4]);
  }
  function tallWall(parent,openings,keep=()=>true){
    for(let row=0;row<8;row++)for(let col=0;col<17;col++){
      const x=-7.65+col*.94+(row%2)*.47,y=.23+row*.46;
      if(x>7.65)continue;
      if(openings.some(([cx,r,spring])=>Math.abs(x-cx)<r+.42 && y<spring+Math.sqrt(Math.max(0,(r+.42)**2-(x-cx)**2))+.15))continue;
      const m=stone[Math.floor(rand(0,5))];
      if(keep(x))block(x,y,-7.75,.89,.42,.7,m,0,parent);
    }
    for(let i=0;i<15;i++)if(keep(-7.35+i*1.05))block(-7.35+i*1.05,3.83,-7.75,1.01,.23,.84,stone[2],0,parent);
  }
  tallWall(north,[[0,1.5,2.0]],forestWalls?()=>false:undefined);tallWall(west,gateHall?[]:[[3.4,1.2,1.65],[-2.25,1.2,1.65]],forestWalls?()=>false:undefined);
  // Low cutaway walls preserve the shape without concealing the fighting space.
  if(!forestWalls)for(let row=0;row<2;row++)for(let i=0;i<17;i++){
    const p=-7.65+i*.94+(row%2)*.47;if(p>7.7)continue;
    if(!gateHall||Math.abs(p)>1.95)block(p,.23+row*.44,7.75,.89,.40,.7,stone[(i+row)%4]);block(7.75,.23+row*.44,p,.7,.40,.89,stone[(i+row+1)%4]);
  }
  if(!forestWalls)for(let i=0;i<16;i++){
    if(!gateHall||Math.abs(-7.5+i)>2.05)block(-7.5+i,1.0,7.75,.97,.18,.84,stone[2]);block(7.75,1.0,-7.5+i,.84,.18,.97,stone[2]);
  }
  // Piers differ in crown height, keeping the silhouette from looking stamped.
  for(const [x,z,h] of [[-7.7,-7.7,4.30],[-7.7,7.7,1.40],[7.7,-7.7,4.03],[7.7,7.7,1.22],[-7.7,-.7,3.82]]){
    const keep=!forestWalls;  // (--forest-walls: the piers are the forest-prison corner and short pillars)
    for(let y=.23;y<h-.2;y+=.46){const m=stone[Math.floor(rand(0,3))];if(keep)block(x,y,z,.97,.42,.97,m);}
    if(keep)block(x,h,z,1.16,.22,1.16,stone[2]);
  }
  // stoneless: only the iron and the dark recess (the stone round it is the forest-prison cell-arch wall).
  function barredArch(cx,r,spring,parent,open=false,stoneless=false){
    // Actual hole and dark recess behind the iron, rather than a barred decal on masonry.
    const shape=new T.Shape();shape.moveTo(-r,0);shape.lineTo(r,0);shape.lineTo(r,spring);shape.absarc(0,spring,r,0,Math.PI,false);shape.closePath();
    if(!open){const recess=mesh(new T.ShapeGeometry(shape,12),black,parent);recess.position.set(cx,.02,-8.02);}
    if(!stoneless)for(const side of [-1,1])for(let y=.22;y<spring;y+=.44)block(cx+side*(r+.25),y,-7.63,.46,.40,.95,stone[2],0,parent);
    const count=r>1.3?11:9;
    if(!stoneless)for(let i=0;i<count;i++){
      const a=(i+.5)*Math.PI/count;
      const stoneBlock=block(cx+Math.cos(a)*(r+.23),spring+Math.sin(a)*(r+.23),-7.63,.45,.50,.96,i===Math.floor(count/2)?stone[4]:stone[2],0,parent);stoneBlock.rotation.z=a-Math.PI/2;
    }
    if(!stoneless)block(cx,.055,-7.40,r*2+.6,.11,1.10,stone[2],0,parent);
    const gate=new T.Group();parent.add(gate);
    gate.position.set(open?cx-r:cx,0,-7.29);if(open)gate.rotation.y=Math.PI/2;
    const gx=open?r:0,n=Math.floor(r*2/.26);
    for(let i=0;i<=n;i++){
      const x=-r+.13+i*(r*2-.26)/n,top=spring+Math.sqrt(Math.max(0,r*r-x*x))-.12;
      block(gx+x,top/2+.04,0,.055,top,.065,iron,0,gate);
    }
    for(const y of [.35,1.20,2.05])if(y<spring+r-.2)block(gx,y,.06,r*2-.08,.09,.08,ironEdge,0,gate);
    block(gx+.30,1.12,.13,.23,.28,.11,iron,0,gate);
    block(gx+.30,1.14,.20,.045,.06,.015,black,0,gate);
  }
  // (--forest-walls: only the iron, sized to the gate arch's hole, measured 2026-10-10: 2.9 m wide, its top 3.4 m up)
  if(forestWalls)barredArch(0,1.45,1.95,north,false,true);else barredArch(0,1.5,2.0,north);
  if(gateHall){
    barredArch(0,1.5,2.0,south,true);
    // Stone shoulders support the entry gate's high sconces above the low cutaway wall.
    for(const x of [-2.25,2.25]){
      for(let row=0;row<6;row++)block(x,.23+row*.46,7.43,.84,.42,.95,stone[row%3]);
      block(x,2.91,7.43,1.0,.22,1.08,stone[2]);
    }
  }
  // (--forest-walls: the bars sized to the cell-arch wall's holes, measured 2026-10-10: 2.14 and 2.46 m wide, their
  // tops 2.6 m up)
  else if(forestWalls){barredArch(3.4,1.07,1.53,west,false,true);barredArch(-2.25,1.2,1.4,west,true,true);}
  else{barredArch(3.4,1.2,1.65,west);barredArch(-2.25,1.2,1.65,west,true);}
  // Separate starting room beyond the selected existing gate, not inside the yard.
  // This group cancels the stage quarter-turn: its axes are world-aligned in game.
  if(!gateHall){
  const cell=new T.Group();world.add(cell);cell.position.set(-10.25,0,2.25);cell.rotation.y=-Math.PI/2;
  block(0,-.66,0,4.8,1.15,4.8,dark,0,cell);
  block(0,-.1,0,4.7,.2,4.7,stone[0],0,cell);
  for(let row=0;row<5;row++)for(let col=0;col<5;col++)block(-1.9+col*.95,-.06,-1.9+row*.95,.89,.14,.89,stone[(row+col)%4],0,cell);
  for(let row=0;row<6;row++)for(let i=0;i<5;i++)block(-2.25,.22+row*.43,-1.9+i*.95,.30,.40,.90,stone[(row+i)%3],0,cell);
  for(let row=0;row<2;row++)for(let i=0;i<5;i++){
    block(2.25,.22+row*.43,-1.9+i*.95,.30,.40,.90,stone[(row+i)%3],0,cell);
    block(-1.9+i*.95,.22+row*.43,2.25,.90,.40,.30,stone[(row+i+1)%3],0,cell);
  }
  for(let i=0;i<5;i++){
    block(-2.25,2.67,-1.9+i*.95,.44,.18,.94,stone[2],0,cell);
    block(2.25,1.0,-1.9+i*.95,.44,.18,.94,stone[2],0,cell);
    block(-1.9+i*.95,1.0,2.25,.94,.18,.44,stone[2],0,cell);
  }
  if(!forestWalls){  // (--forest-walls: the Act 1 kit's bed)
  block(-1.2,.32,.5,.70,.16,1.55,wood,0,cell);
  for(const x of [-1.47,-.93])for(const z of [-.13,1.13])block(x,.15,z,.09,.30,.09,wood,0,cell);
  block(-1.2,.44,.5,.66,.09,1.47,moss,0,cell);
  block(-1.2,.51,.96,.55,.10,.30,stone[4],0,cell);
  }
  const bowl=mesh(new T.LatheGeometry([new T.Vector2(.07,0),new T.Vector2(.16,.04),new T.Vector2(.20,.15),new T.Vector2(.17,.15),new T.Vector2(.11,.045)],8),iron,cell);bowl.position.set(1.5,.02,1.55);
  }
  function crate(x,z,s,y=0,rot=0){
    const g=new T.Group();world.add(g);g.position.set(x,y,z);g.rotation.y=rot;
    block(0,s/2,0,s,s,s,wood,0,g);
    for(const side of [-1,1]){
      for(const edge of [-1,1]){block(edge*s*.43,s/2,side*(s*.5+.015),s*.09,s,.06,woodEdge,0,g);block(0,s*(edge>0?.94:.06),side*(s*.5+.015),s,.08,.06,woodEdge,0,g);}
      const brace=block(0,s/2,side*(s*.5+.04),s*.085,s*1.13,.045,woodEdge,0,g);brace.rotation.z=side*.70;
    }
    for(let i=0;i<4;i++)block(-s*.36+i*s*.24,s+.018,0,s*.20,.036,s*.9,woodEdge,0,g);
  }
  function barrel(x,z,s){
    const g=new T.Group();world.add(g);g.position.set(x,0,z);g.rotation.y=rand(0,1);g.scale.setScalar(s);
    mesh(new T.LatheGeometry([new T.Vector2(.34,0),new T.Vector2(.42,.22),new T.Vector2(.45,.5),new T.Vector2(.41,.82),new T.Vector2(.34,1)],10),wood,g);
    for(const y of [.12,.82])ring(0,y,0,y<.2?.39:.41,.04,iron,g);
    const lid=mesh(new T.CylinderGeometry(.33,.33,.045,10),woodEdge,g);lid.position.y=.985;
    for(let i=0;i<10;i++){const a=i*Math.PI/5;beam([Math.cos(a)*.40,.16,Math.sin(a)*.40],[Math.cos(a)*.435,.71,Math.sin(a)*.435],.011,black,g);}
  }
  // (--forest-walls: the props where the target picture has them, 2026-10-10: no crates by the cell's way out, no
  // barrels in the left corner; the barrel and small crate in the right corner, on the picture's spots)
  if(!forestWalls){crate(-5.92,4.32,.94,0,.06);crate(-6.10,4.34,.65,.94,-.12);}
  if(!forestWalls){crate(6.05,-5.80,1.12,0,-.08);crate(6.10,-5.80,.76,1.12,.12);}  // (--forest-walls: the corner tree stands there)
  if(!forestWalls){barrel(-5.65,-5.8,1.05);barrel(-4.85,-5.8,.78);}
  if(!forestWalls){barrel(5.40,6.02,.95);crate(6.24,6.08,.78,0,-.13);}  // (--forest-walls: the Act 1 kit's barrel and crate)
  // Recessed square drain. It stays flush with the walking surface. (--forest-walls: the Act 1 kit's grate)
  if(!forestWalls){block(.0,.017,.8,1.1,.028,1.1,black);
  for(const s of [-1,1]){block(s*.57,.047,.8,.08,.06,1.22,ironEdge);block(0,.047,.8+s*.57,1.22,.06,.08,ironEdge);}
  for(let i=-2;i<=2;i++){block(i*.18,.043,.8,.047,.03,1.04,iron);block(0,.043,.8+i*.18,1.04,.03,.047,iron);}}
  // Sparse rubble and moss only around the perimeter. (--forest-walls: none, the user's call 2026-10-11)
  if(!forestWalls)for(let i=0;i<55;i++){
    const edge=i%4,a=rand(-7.1,7.1),b=rand(6.8,7.30),x=edge<2?a:(edge===2?-b:b),z=edge<2?(edge===0?-b:b):a;
    if(i%3===0){const o=mesh(new T.DodecahedronGeometry(rand(.11,.23),0),stone[i%4]);o.position.set(x,.11,z);o.rotation.set(rand(0,2),rand(0,2),rand(0,2));o.scale.y=.65;}
    else{const o=mesh(new T.CircleGeometry(rand(.12,.35),6),moss);o.rotation.x=-Math.PI/2;o.position.set(x,.032,z);}
  }
  // Four fixed sconces, each with three separate animated faceted flames.
  torchPositions.forEach(([x,y,z],index)=>{
    const g=new T.Group();world.add(g);g.position.set(x,y,z);if(index===2||index===3)g.rotation.y=Math.PI/2;
    if(gateHall&&index>=4)g.rotation.y=Math.PI;
    block(0,-.24,-.17,.20,.48,.08,iron,0,g);
    beam([0,-.3,-.13],[0,-.16,.15],.055,iron,g);
    const cup=mesh(new T.CylinderGeometry(.16,.09,.22,7),iron,g);cup.position.set(0,-.07,.15);
    for(let k=0;k<3;k++){
      const f=mesh(new T.ConeGeometry(k===0?.115:.075,k===0?.57:.35,5),k===1?cream:orange,g);
      f.position.set((k-1)*.06,k===0?.30:.24,.15);f.rotation.z=(k-1)*.18;
      f.name=`PrisonFlame${index*3+k}`;animated.push(f);
    }
  });
}
// Bake static meshes by material, preserving only flame transforms as separate nodes.
world.updateMatrixWorld(true);
const animatedSet=new Set(animated),batches=new Map();
world.traverse(n=>{
  if(!n.isMesh||animatedSet.has(n))return;
  const key=n.material.uuid;if(!batches.has(key))batches.set(key,{material:n.material,geometries:[]});
  const g=n.geometry.index?n.geometry.toNonIndexed():n.geometry.clone();g.applyMatrix4(n.matrixWorld);g.deleteAttribute('uv');g.deleteAttribute('normal');g.computeVertexNormals();batches.get(key).geometries.push(g);
});
const result=new T.Group();result.name='LowPolyPrison';let i=0,triangles=0;
for(const {material,geometries} of batches.values()){
  const g=mergeGeometries(geometries);triangles+=g.attributes.position.count/3;
  const m=new T.Mesh(g,material);m.name=`PrisonStoneAndProps${i++}`;result.add(m);
}
for(const flame of animated){const transform=flame.matrixWorld.clone();flame.removeFromParent();transform.decompose(flame.position,flame.quaternion,flame.scale);result.add(flame);triangles+=(flame.geometry.index?.count??flame.geometry.attributes.position.count)/3;}
await mkdir(out,{recursive:true});
const data=await new GLTFExporter().parseAsync(result,{binary:true,onlyVisible:true});
const stem=gateHall?'prison_gate_hall':'low_poly_prison';
await writeFile(path.join(out,stem+(gateHall&&blockout?'_blockout':'')+'.glb'),Buffer.from(data));
await writeFile(path.join(out,gateHall?(blockout?'gate-hall-blockout-layout.json':'gate-hall-layout.json'):(forestWalls?'forest-walls-layout.json':'layout.json')),JSON.stringify({square_size:16.5,torches:torchPositions,obstacles:boxes,static_batches:batches.size,triangles,bytes:data.byteLength,blockout,gateHall},null,2));
console.log(JSON.stringify({blockout,static_batches:batches.size,flames:animated.length,triangles,bytes:data.byteLength}));
