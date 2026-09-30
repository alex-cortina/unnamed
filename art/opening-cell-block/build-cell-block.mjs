// Rebuild: node build-cell-block.mjs <three package directory> <output directory> [--blockout]
// Floor in metres at y=0. Camera is the game's southeast 45-degree orthographic view.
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
const world=new T.Group(),animated=[],obstacles=[],torches=[];
let seed=198441;
function rand(a=0,b=1){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return a+(b-a)*seed/4294967296;}
const mat=(color,extra={})=>new T.MeshStandardMaterial({color,roughness:.92,flatShading:true,...extra});
const stone=['#666973','#74757b','#5c626d','#7f807e','#676773'].map(c=>mat(c));
const vertexStone=mat('#ffffff',{vertexColors:true}),foundation=mat('#282e3a'),mortar=mat('#303440');
const palette={stone,wood:mat('#544031'),woodLight:mat('#776047'),woodDark:mat('#332a24'),iron:mat('#252c35'),rust:mat('#674d3e'),cloth:mat('#513333',{side:T.DoubleSide}),clothDark:mat('#382830',{side:T.DoubleSide}),straw:mat('#8b7950'),moss:mat('#485139'),glyph:mat('#b88a50')};
const ember=mat('#ff9e3c',{emissive:'#ff6b14',emissiveIntensity:2.0}),flameWhite=mat('#fff0bc',{emissive:'#ffd47c',emissiveIntensity:3.0});
function mesh(g,m,p=world){const n=new T.Mesh(g,m);p.add(n);return n;}
const cache=new Map();
function bevel(w,h,d){
  const key=[w,h,d].join('/');if(cache.has(key))return cache.get(key);
  const b=Math.min(.045,w*.14,h*.14,d*.14),s=new T.Shape();
  s.moveTo(-w/2+b,-h/2+b);s.lineTo(w/2-b,-h/2+b);s.lineTo(w/2-b,h/2-b);s.lineTo(-w/2+b,h/2-b);s.closePath();
  const g=new T.ExtrudeGeometry(s,{depth:d-2*b,bevelEnabled:true,bevelSegments:1,steps:1,bevelSize:b,bevelThickness:b,curveSegments:1});g.translate(0,0,-d/2+b);cache.set(key,g);return g;
}
function block(x,y,z,w,h,d,m=stone[0],rot=0,p=world){const n=mesh(blockout?new T.BoxGeometry(w,h,d):bevel(w,h,d),m,p);n.position.set(x,y,z);n.rotation.y=rot;return n;}
function beam(a,b,r,m=palette.iron,p=world,r2=r){const a3=new T.Vector3(...a),b3=new T.Vector3(...b),delta=b3.clone().sub(a3);const n=mesh(new T.CylinderGeometry(r2,r,delta.length(),6),m,p);n.position.copy(a3.add(b3).multiplyScalar(.5));n.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),delta.normalize());return n;}
function group(x=0,z=0,yaw=0){const g=new T.Group();g.position.set(x,0,z);g.rotation.y=yaw;world.add(g);return g;}
function collider(cx,cz,w,d){obstacles.push([cx-w/2,cz-d/2,w,d]);}
// Layout shared by the blockout, full art and runtime collision import.
const gates=[-5.15,0,5.15];
const north=group(0,-3.55),west=group(-8,0,Math.PI/2),back=group(0,-7),nearCell=group(3.25,3.8,Math.PI/2);
block(0,-.57,0,17,1.0,15,foundation);
block(0,-.08,0,16.45,.15,14.4,mortar);
collider(0,-7,16.5,.75);collider(-8,0,.75,14.7);collider(8,0,.75,14.7);collider(0,7,16.5,.75);
for(const x of [-2.57,2.57])collider(x,-5.25,.55,3.5);
// Fronts: leave only the left-hand gate open.
for(const [a,b] of [[-8,-6.15],[-4.15,8]])collider((a+b)/2,-3.55,b-a,.7);
// Short upper-cell partitions and the foreground holding cell.
collider(5.65,1.65,4.75,.55);collider(3.25,4.35,.40,5.0);
// Open gate folds northward from its left hinge; it stays beside the passage.
collider(-6.12,-4.45,.16,1.8);

if(blockout){
  block(0,2.15,-7,16.5,4.3,.75,stone[0]);block(-8,2.15,0,.75,4.3,14.7,stone[0]);
  block(8,.65,0,.75,1.3,14.7,stone[0]);block(0,.65,7,16.5,1.3,.75,stone[0]);
  for(const x of [-2.57,2.57])block(x,1.85,-5.25,.55,3.7,3.5,stone[2]);
  let a=-8;for(const cx of gates){const b=cx-1;block((a+b)/2,1.9,-3.55,b-a,3.8,.7,stone[1]);block(cx,3.5,-3.55,2,.6,.7,stone[1]);a=cx+1;}
  block((a+8)/2,1.9,-3.55,8-a,3.8,.7,stone[1]);
  block(5.65,1.4,1.65,4.75,2.8,.55,stone[2]);block(3.25,1.3,4.35,.2,2.6,5,palette.iron);
  for(const cx of [0,5.15])block(cx,1.45,-3.54,2,2.9,.08,palette.iron);
}else{
  await buildFinishedRoom();
  const {addProps}=await import('./props.mjs');
  const props=addProps({T,world,block,beam,mesh,mat,rand,palette});
  obstacles.push(...props.obstacles);
}

// Batch static geometry by material. Animated flames keep their own transforms.
world.updateMatrixWorld(true);
const animatedSet=new Set(animated),batches=new Map();
world.traverse(n=>{
  if(!n.isMesh||animatedSet.has(n))return;
  let front=false;for(let p=n;p;p=p.parent)if(p.userData.cellFront)front=true;
  const key=n.material.uuid+(front?'/front':'');if(!batches.has(key))batches.set(key,{material:n.material,geometries:[],front});
  const g=n.geometry.index?n.geometry.toNonIndexed():n.geometry.clone();g.applyMatrix4(n.matrixWorld);g.deleteAttribute('uv');g.deleteAttribute('uv1');g.deleteAttribute('uv2');g.deleteAttribute('normal');g.computeVertexNormals();
  if(n.material.vertexColors&&!g.hasAttribute('color'))g.setAttribute('color',new T.Float32BufferAttribute(new Float32Array(g.attributes.position.count*3).fill(1),3));
  batches.get(key).geometries.push(g);
});
const result=new T.Group();result.name='OpeningCellBlock';let triangles=0,index=0;
for(const {material,geometries,front} of batches.values()){
  const g=mergeGeometries(geometries);triangles+=g.attributes.position.count/3;
  const m=new T.Mesh(g,material);m.name=`${front?'CellFront':'CellBlockBatch'}${index++}`;result.add(m);
}
for(const f of animated){const transform=f.matrixWorld.clone();f.removeFromParent();transform.decompose(f.position,f.quaternion,f.scale);result.add(f);triangles+=(f.geometry.index?.count??f.geometry.attributes.position.count)/3;}
await mkdir(out,{recursive:true});
const data=await new GLTFExporter().parseAsync(result,{binary:true,onlyVisible:true});
const stem=blockout?'opening_cell_block_blockout':'opening_cell_block';
await writeFile(path.join(out,stem+'.glb'),Buffer.from(data));
await writeFile(path.join(out,blockout?'blockout-layout.json':'layout.json'),JSON.stringify({spawn:[-5.35,0,-4.25],bounds:[-7.65,-6.65,15.3,13.3],obstacles,torches,light_energy:16,triangles,static_batches:batches.size,flames:animated.length,blockout},null,2));
console.log(JSON.stringify({blockout,triangles,static_batches:batches.size,flames:animated.length,bytes:data.byteLength}));

async function buildFinishedRoom(){
  north.userData.cellFront=true;
  const TAU=Math.PI*2;
  // Each block has its own eight-corner profile and uneven chamfer. Vertex tints
  // shade its weathered lower edges without baking any torchlight into the art.
  function rockGeometry(w,h,d,colour,bevelSize=.035){
    const b=Math.min(bevelSize,w*.12,h*.15,d*.15),s=new T.Shape();
    const a=rand(.045,.11)*Math.min(w,h),c=rand(.04,.12)*Math.min(w,h);
    const pts=[[-w/2+b+a,-h/2+b],[w/2-b-c,-h/2+b],[w/2-b,-h/2+b+c],[w/2-b,h/2-b-a],[w/2-b-a,h/2-b],[-w/2+b+c,h/2-b],[-w/2+b,h/2-b-c],[-w/2+b,-h/2+b+a]];
    pts.forEach((p,i)=>i?s.lineTo(...p):s.moveTo(...p));s.closePath();
    const g=new T.ExtrudeGeometry(s,{depth:d-2*b,bevelEnabled:true,bevelSegments:1,steps:1,bevelSize:b,bevelThickness:b,curveSegments:1});g.translate(0,0,-d/2+b);
    const colors=[],positions=g.attributes.position,normals=g.attributes.normal;
    const base=new T.Color(colour).multiplyScalar(rand(.84,1.09));
    for(let i=0;i<positions.count;i++){
      const x=positions.getX(i),y=positions.getY(i),z=positions.getZ(i),ny=normals.getY(i);
      const grain=Math.sin(x*21+y*14+z*18)*Math.cos(x*37-z*11)*.018;
      const edge=normals.getZ(i)>.97?1.0:1.03;
      const shade=(.86+.14*(y/h+.5)+grain)*(ny<-.5?.83:edge);
      colors.push(base.r*shade,base.g*shade,base.b*shade);
    }
    g.setAttribute('color',new T.Float32BufferAttribute(colors,3));return g;
  }
  function stoneBlock(x,y,z,w,h,d,p=world,colour='#73757c',rz=0){
    const n=mesh(rockGeometry(w,h,d,colour),vertexStone,p);n.position.set(x,y,z);n.rotation.z=rz;return n;
  }
  function crack(x,y,z,w,h,p=world){
    let a=[x-w*.28,y+h*.46,z];
    const points=[[x-w*.12,y+h*.16,z+.002],[x+w*.04,y-h*.02,z+.002],[x-w*.05,y-h*.43,z+.002]];
    for(const b of points){beam(a,b,.008,mortar,p);a=b;}
    beam(points[1],[x+w*.31,y-h*.19,z+.002],.005,mortar,p);
  }
  // Staggered, irregular flags. They use the same mass and cracks as the target,
  // with a fine dark mortar bed instead of a square checkerboard.
  let z=-6.94,row=0;
  while(z<6.94){
    const depth=Math.min(rand(.55,.89),7.0-z);let x=-7.93-(row%2)*.32;
    while(x<7.93){
      const width=rand(.57,1.16),a=Math.max(-7.93,x),b=Math.min(7.93,x+width);
      if(b-a>.12){
        const color=['#626168','#6e6971','#5d6169','#716a69','#616164'][Math.floor(rand(0,5))];
        const g=rockGeometry(b-a-.028,depth-.028,.12,color,.011);g.rotateX(-Math.PI/2);
        const n=mesh(g,vertexStone);n.position.set((a+b)/2,-.04+rand(-.009,.008),z+depth/2);n.rotation.y=rand(-.012,.012);
        if(rand()<.09){
          const c=(a+b)/2,cz=z+depth/2;
          beam([c-width*.3,.026,cz-depth*.12],[c-width*.05,.026,cz+depth*.13],.008,mortar);
          beam([c-width*.05,.026,cz+depth*.13],[c+width*.26,.026,cz+depth*.22],.007,mortar);
        }
      }x+=width;
    }z+=depth;row++;
  }
  // Exposed foundation courses along the front edges; no featureless plinth face.
  for(let row=0;row<2;row++)for(let i=0;i<18;i++){
    const x=-8.04+i*.94+(row%2)*.18;if(x>8.2)continue;
    stoneBlock(x,-.27-row*.38,7.48,.90,.35,.18,world,'#414753');
  }
  for(let row=0;row<2;row++)for(let i=0;i<16;i++){
    const n=stoneBlock(8.48,-.27-row*.38,-7.1+i*.94,.90,.35,.18,world,'#414753');n.rotation.y=Math.PI/2;
  }
  // Build masonry by clipping each course around the arch's OUTER contour.
  function wall(p,start,end,height,thickness,openings=[]){
    const rows=Math.ceil(height/.49),step=height/rows;
    for(let j=0;j<rows;j++){
      const y=(j+.5)*step,low=j*step,intervals=[];
      for(const c of openings){
        const dy=Math.max(0,low-2.1),r=1.44;
        if(dy<r)intervals.push([c-Math.sqrt(r*r-dy*dy)-.01,c+Math.sqrt(r*r-dy*dy)+.01]);
      }
      let cursor=start;const spans=[];
      for(const [a,b] of intervals){if(a>cursor)spans.push([cursor,Math.min(a,end)]);cursor=Math.max(cursor,b);}
      if(cursor<end)spans.push([cursor,end]);
      for(const [a,b] of spans){
        let x=a;while(x<b-.03){
          let width=Math.min(rand(.67,1.10),b-x);if(b-x-width<.23)width=b-x;
          const xx=x+width/2,hh=step-.031;
          stoneBlock(xx,y,rand(-.012,.012),width-.032,hh,thickness+rand(-.025,.022),p,'#6b6e75',rand(-.010,.010));
          if(rand()<.095&&width>.4)crack(xx,y,thickness/2+.011,width,hh,p);
          // Small mineral scars on a few blocks catch the warm light.
          if(rand()<.045)block(xx+width*.19,y+.03,thickness/2+.013,.12,.024,.006,stone[2],0,p);
          x+=width;
        }
      }
    }
    // Broken, slightly tilted caps along the silhouette.
    let x=start;while(x<end-.06){const w=Math.min(rand(.70,1.05),end-x);const n=stoneBlock(x+w/2,height+.095+rand(-.035,.035),0,w-.025,.21,thickness+.17,p,'#878889');n.rotation.z=rand(-.018,.018);x+=w;}
  }
  wall(back,-8.3,8.3,4.3,.75);
  wall(west,-7.3,7.3,4.3,.75);
  wall(north,-8.0,8.0,3.93,.72,gates);
  const south=group(0,7),east=group(8,0,Math.PI/2);
  wall(south,-8,8,1.28,.72);wall(east,-7,7,1.28,.72);
  // Divisions between real cell interiors, not flat black doorway pictures.
  for(const x of [-2.57,2.57]){const p=group(x,-5.3,Math.PI/2);wall(p,-1.7,1.7,3.65,.54);}
  function pier(x,z,height,p=world){
    stoneBlock(x,.12,z,1.08,.24,1.08,p,'#75777e');
    for(let y=.43;y<height-.24;y+=.41)stoneBlock(x,y,z,.81+(Math.floor(y*3)%2)*.035,.375,.85,p,'#6d7079');
    stoneBlock(x,height-.15,z,1.03,.19,1.05,p,'#8a8b8b');
    stoneBlock(x,height+.04,z,1.14,.19,1.14,p,'#81828a');
  }
  for(const x of [-8,-2.57,2.57,8])pier(x,0,4.26,north);
  pier(-8,-7,4.55);pier(8,-7,4.55);pier(-8,7,1.60);pier(8,7,1.60);
  pier(-8,1.4,4.35);pier(3.25,1.65,2.9);pier(3.25,6.7,2.4);
  // Voussoirs are true tapered blocks, with tight radial joints and a heavier key.
  function arch(cx,p){
    for(const sign of [-1,1])for(let row=0;row<6;row++)stoneBlock(cx+sign*1.215,.175+row*.35,0,.405,.325,.97,p,'#898487');
    for(let i=0;i<11;i++){
      const a0=i*Math.PI/11+.013,a1=(i+1)*Math.PI/11-.013,r=1.02,outer=i===5?1.53:1.43;
      const s=new T.Shape();s.moveTo(cx+r*Math.cos(a0),2.1+r*Math.sin(a0));s.lineTo(cx+outer*Math.cos(a0),2.1+outer*Math.sin(a0));s.lineTo(cx+outer*Math.cos(a1),2.1+outer*Math.sin(a1));s.lineTo(cx+r*Math.cos(a1),2.1+r*Math.sin(a1));s.closePath();
      const g=new T.ExtrudeGeometry(s,{depth:.91,bevelEnabled:true,bevelSegments:1,steps:1,bevelThickness:.018,bevelSize:.018,curveSegments:1});g.translate(0,0,-.455);
      mesh(g,stone[i%stone.length],p);
    }
    stoneBlock(cx,.035,.08,2.72,.07,1.08,p,'#8b8683');
  }
  function gate(cx,p,open=false){
    const g=new T.Group();p.add(g);g.position.set(open?cx-1:cx,.04,.0);if(open)g.rotation.y=Math.PI/2;
    const offset=open?1:0;
    // Blacksmith's flattened rods; slightly bowed tips and spear heads.
    for(let i=0;i<8;i++){
      const x=-.91+i*.26,top=2.08+Math.sqrt(Math.max(0,.93*.93-x*x));
      block(offset+x,top/2,0,.054,top,.075,palette.iron,0,g);
      for(const y of [.33,1.19,2.02]){
        const rivet=mesh(new T.SphereGeometry(.042,6,4),palette.rust,g);rivet.position.set(offset+x,y,.085);rivet.scale.z=.50;
      }
      const tip=mesh(new T.ConeGeometry(.061,.18,4),palette.iron,g);tip.position.set(offset+x,top+.015,0);
    }
    for(const y of [.33,1.19,2.02])block(offset,y,.04,1.96,.10,.07,palette.iron,0,g);
    for(const x of [-.98,.98])block(offset+x,1.15,0,.087,2.3,.11,palette.iron,0,g);
    for(let i=0;i<13;i++){
      const a0=i*Math.PI/13,a1=(i+1)*Math.PI/13;
      beam([offset+.98*Math.cos(a0),2.08+.98*Math.sin(a0),0],[offset+.98*Math.cos(a1),2.08+.98*Math.sin(a1),0],.048,palette.iron,g);
    }
    block(offset+.25,1.16,.12,.25,.36,.075,palette.rust,0,g);
    block(offset+.25,1.18,.165,.032,.075,.012,palette.woodDark,0,g);
    for(const y of [.46,1.93]){block(offset-.99,y,0,.17,.13,.17,palette.rust,0,g);beam([offset-.99,y-.12,0],[offset-.99,y+.12,0],.055,palette.iron,g);}
    const handle=mesh(new T.TorusGeometry(.095,.018,5,12),palette.iron,g);handle.position.set(offset+.60,1.2,.13);
  }
  gates.forEach((cx,i)=>{arch(cx,north);gate(cx,north,i===0);});
  // Two vertical grilles on the west wall break up the solid mass, with recessed
  // slate framing and stone sills rather than artificial luminous windows.
  for(const z of [-3.9,3.55]){
    const p=group(-7.595,z,Math.PI/2);
    block(0,2.30,0,1.35,1.75,.018,palette.woodDark,0,p);
    for(const x of [-.72,.72])stoneBlock(x,2.3,.09,.17,1.95,.26,p,'#7c7e83');
    for(const y of [1.38,3.22])stoneBlock(0,y,.09,1.60,.20,.30,p,'#7c7e83');
    for(let i=-2;i<=2;i++)block(i*.23,2.3,.13,.045,1.70,.06,palette.iron,0,p);
    for(const y of [1.8,2.8])block(0,y,.16,1.30,.07,.07,palette.iron,0,p);
  }
  // Foreground cell: a low masonry back and a fine iron screen, allowing the
  // camera to see both the corridor and the prisoner-sized space behind it.
  const partition=group(5.65,1.65);wall(partition,-2.37,2.37,1.23,.55);
  for(let i=0;i<16;i++){
    const z=1.93+i*.305;block(3.25,1.39,z,.065,2.63,.062,palette.iron);
    const tip=mesh(new T.ConeGeometry(.07,.20,4),palette.iron);tip.position.set(3.25,2.79,z);
  }
  for(const y of [.38,1.18,2.33])block(3.25,y,4.26,.10,.11,4.86,palette.iron);
  block(3.14,1.21,3.94,.09,.31,.23,palette.rust);
  // Heavy iron baskets, fire rising in irregular lobes rather than a single cone.
  function torch(x,y,z,yaw=0,stand=false){
    const p=group(x,z,yaw);p.position.y=y;
    if(stand){
      stoneBlock(0,-y+.14,0,.78,.27,.78,p,'#707079');
      stoneBlock(0,-y+.40,0,.51,.25,.51,p,'#5c606b');
      const post=mesh(new T.CylinderGeometry(.19,.28,y-.45,6),palette.iron,p);post.position.y=-(y-.45)/2;
      block(0,-.16,0,.48,.16,.48,palette.iron,0,p);
      collider(x,z,.72,.72);
    }else{
      block(0,-.42,-.27,.22,.70,.07,palette.iron,0,p);
      beam([0,-.62,-.24],[0,-.24,.05],.055,palette.iron,p);
      beam([0,-.44,-.24],[0,-.24,.05],.047,palette.iron,p);
    }
    const cup=mesh(new T.CylinderGeometry(.235,.135,.29,8,1,true),palette.iron,p);cup.position.y=-.12;
    for(let k=0;k<7;k++){
      const a=k*TAU/7;beam([Math.cos(a)*.13,-.27,Math.sin(a)*.13],[Math.cos(a)*.25,.12,Math.sin(a)*.25],.024,palette.iron,p);
    }
    const coal=mesh(new T.CylinderGeometry(.20,.16,.065,8),ember,p);coal.position.y=.015;
    for(let k=0;k<5;k++){
      const h=k===0?.73:rand(.35,.57),r=k===0?.135:rand(.07,.115);
      const shape=new T.LatheGeometry([new T.Vector2(.035,0),new T.Vector2(r,.10),new T.Vector2(r*.78,h*.48),new T.Vector2(r*.33,h*.72),new T.Vector2(0,h)],5);
      const f=mesh(shape,k===0||k===3?flameWhite:ember,p);f.position.set(k===0?0:rand(-.11,.11),.01,k===0?0:rand(-.1,.1));f.rotation.z=rand(-.28,.28);f.name=`TorchFlame${animated.length}`;animated.push(f);
    }
    torches.push([x,y+.27,z]);
  }
  torch(-7.34,2.05,-.1,Math.PI/2);
  torch(-3.32,2.48,-2.94);torch(2.57,2.48,-2.94);torch(6.57,2.42,-2.98);
  torch(-6.72,2.0,-6.35);torch(.25,1.50,-5.65,0,true);
  torch(-4.75,1.58,4.6,0,true);torch(5.95,1.58,4.5,0,true);
  // Mason's chalk marks and a few faint ochre glyphs are sparse environmental
  // details, drawn as small angular line segments rather than readable text.
  function glyph(x,y,z,p){
    const points=[[0,.36],[0,-.36],[-.20,.13],[.2,-.10],[0,-.36],[-.19,-.10],[.2,.13],[0,.36]];
    for(let i=1;i<points.length;i++)beam([x+points[i-1][0],y+points[i-1][1],z],[x+points[i][0],y+points[i][1],z],.010,palette.glyph,p);
  }
  glyph(-3.46,2.3,.375,north);glyph(3.55,2.7,.375,north);
  // Drain and dark damp pockets at the edges help ground the clean stone shapes.
  const grate=group(-.75,2.2);
  block(0,.022,0,.64,.025,.64,palette.woodDark,0,grate);
  for(const sign of [-1,1]){block(sign*.36,.05,0,.08,.06,.80,stone[0],0,grate);block(0,.05,sign*.36,.80,.06,.08,stone[0],0,grate);}
  for(let i=-2;i<=2;i++){block(i*.12,.064,0,.04,.028,.66,palette.rust,0,grate);}
}
