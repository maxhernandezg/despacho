package com.citt.persistence.services;

import com.citt.exceptions.DespachoNotFoundException;
import com.citt.persistence.entity.Despacho;
import com.citt.persistence.repository.DespachoRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Optional;

@Service
public class DespachoServiceImpl implements DespachoService{

    private static final Logger log = LoggerFactory.getLogger(DespachoServiceImpl.class);

    @Autowired
    private DespachoRepository despachoRepository;

    @Override
    public List<Despacho> findAllDespachos() {
        return despachoRepository.findAll();
    }

    @Override
    public Despacho saveDespacho(Despacho despacho) {
        Despacho guardado = despachoRepository.save(despacho);
        log.info("Despacho creado id={} idCompra={}", guardado.getIdDespacho(), guardado.getIdCompra());
        return guardado;
    }

    @Override
    public Despacho updateDespacho(Long idDespacho, Despacho despacho) throws DespachoNotFoundException {
        return despachoRepository.findById(idDespacho).map(existingDespacho -> {
            existingDespacho.setFechaDespacho(despacho.getFechaDespacho());
            existingDespacho.setPatenteCamion(despacho.getPatenteCamion());
            existingDespacho.setIntento(despacho.getIntento());
            existingDespacho.setIdCompra(despacho.getIdCompra());
            existingDespacho.setDireccionCompra(despacho.getDireccionCompra());
            existingDespacho.setValorCompra(despacho.getValorCompra());
            existingDespacho.setDespachado(despacho.isDespachado());
            log.info("Despacho actualizado id={} despachado={}", idDespacho, existingDespacho.isDespachado());
            return despachoRepository.save(existingDespacho);
        }).orElseThrow(() -> {
            log.warn("Intento de actualizar un despacho inexistente id={}", idDespacho);
            return new DespachoNotFoundException("Despacho no encontrado con ID: " + idDespacho);
        });
    }

    @Override
    public void deleteDespacho(Long idDespacho) throws DespachoNotFoundException {
        Optional<Despacho> despacho = despachoRepository.findById(idDespacho);
        if(!despacho.isPresent()){
            log.warn("Intento de eliminar un despacho inexistente id={}", idDespacho);
            throw new DespachoNotFoundException("¡No es posible eliminar! No existe despacho con el ID:" + idDespacho);
        }else {
            despachoRepository.deleteById(idDespacho);
            log.info("Despacho eliminado id={}", idDespacho);
        }
    }

    @Override
    public Despacho findById(Long idDespacho) throws DespachoNotFoundException {
        Optional<Despacho> despacho = despachoRepository.findById(idDespacho);
        if(!despacho.isPresent()) {
            log.warn("Despacho no encontrado id={}", idDespacho);
            throw new DespachoNotFoundException("¡No existe despacho con el ID:" + idDespacho);
        }
        return despacho.get();
    }
}
