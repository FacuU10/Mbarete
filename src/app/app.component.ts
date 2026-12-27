import { CommonModule } from '@angular/common';
import { Component, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { AlojamientoDescansoComponent } from './components/alojamiento-descanso/alojamiento-descanso.component';
import { ElIberaComponent } from './components/el-ibera/el-ibera.component';
import { EspaciosEditorialComponent } from './components/espacios-editorial/espacios-editorial.component';
import { ExperienciasEditorialComponent } from './components/experiencias-editorial/experiencias-editorial.component';
import { GaleriaComponent } from './components/galeria/galeria.component';
import { HeroComponent } from './components/hero/hero.component';
import { HuespedesComponent } from './components/huespedes/huespedes.component';
import { NuestraCocinaComponent } from './components/nuestra-cocina/nuestra-cocina.component';
import { NuestraEsenciaComponent } from './components/nuestra-esencia/nuestra-esencia.component';
import { SiteHeaderComponent } from './components/site-header/site-header.component';
import { VecinosComponent } from './components/vecinos/vecinos.component';

interface Servicio {
  titulo: string;
  detalle: string;
}

@Component({
  selector: 'app-root',
  standalone: true,
  imports: [CommonModule, FormsModule, AlojamientoDescansoComponent, ElIberaComponent, EspaciosEditorialComponent, ExperienciasEditorialComponent, GaleriaComponent, HeroComponent, HuespedesComponent, NuestraCocinaComponent, NuestraEsenciaComponent, SiteHeaderComponent, VecinosComponent],
  templateUrl: './app.component.html',
  styleUrls: ['./app.css']
})
export class AppComponent {
  readonly logoUrl = 'assets/logo-verde-fondo-blanco.jpg'; 

  readonly servicios = signal<Servicio[]>([
    {
      titulo: 'Piscina y descanso',
      detalle: 'Un rincón para relajarse bajo el sol y disfrutar del aire libre en plena naturaleza.'
    },
    {
      titulo: 'Desayuno casero',
      detalle: 'Comenzá el día con sabores regionales, calidez humana y una experiencia cercana.'
    },
    {
      titulo: 'Asistencia local',
      detalle: 'Te acompañamos para recorrer y disfrutar el Iberá con tranquilidad y recomendaciones útiles.'
    }
  ]);

  readonly puntos = signal<string[]>([
    'Ubicada en la zona de los Esteros del Iberá, en San Miguel, Corrientes',
    'Ideal para familias, parejas y viajeros que buscan desconectarse y recargar energías',
    'Ambiente tranquilo, auténtico y rodeado de naturaleza',
    'Atención cercana, experiencia cálida y descanso sin prisas'
  ]);

  enviarWhatsApp() {
    const mensaje = encodeURIComponent(
      'Hola Posada Mbarete, quiero consultar disponibilidad y conocer más sobre la estadía en los Esteros del Iberá.'
    );
    const url = `https://wa.me/5493764123456?text=${mensaje}`;
    window.open(url, '_blank', 'noopener,noreferrer');
  }
}
