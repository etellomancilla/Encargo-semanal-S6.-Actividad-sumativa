-- CASO 1: Recaudaciones
SELECT 
    TO_CHAR(m.rut_med) || '-' || m.dv_run                  AS RUT_MEDICO,
    
    INITCAP(TRIM(m.pnombre)) || ' ' || 
    INITCAP(TRIM(m.apaterno)) || ' ' || 
    INITCAP(TRIM(m.amaterno))                              AS NOMBRE_MEDICO,
    
    ROUND(SUM(bc.costo))                                   AS TOTAL_RECAUDADO,
    
    UPPER(NVL(uc.nombre, 'SIN UNIDAD ASIGNADA'))           AS UNIDAD_MEDICA

FROM 
    BONO_CONSULTA bc

    INNER JOIN MEDICO m 
        ON bc.rut_med = m.rut_med

    INNER JOIN CARGO c 
        ON m.car_id = c.car_id

    LEFT JOIN UNIDAD_CONSULTA uc 
        ON m.uni_id = uc.uni_id

WHERE 
    EXTRACT(YEAR FROM bc.fecha_bono) = EXTRACT(YEAR FROM SYSDATE) -1
    AND m.car_id NOT IN (
        SELECT car_id 
        FROM CARGO 
        WHERE UPPER(nombre) IN (
            UPPER('Presidente Junta médica'),
            UPPER('Psiquiatra'),
            UPPER('Director Médico')
        )
    )

GROUP BY 
    TO_CHAR(m.rut_med) || '-' || m.dv_run,
    INITCAP(TRIM(m.pnombre)) || ' ' || 
    INITCAP(TRIM(m.apaterno)) || ' ' || 
    INITCAP(TRIM(m.amaterno)),
    UPPER(NVL(uc.nombre, 'SIN UNIDAD ASIGNADA'))
ORDER BY 
    TOTAL_RECAUDADO ASC;
    
       
-- CASO 2: Perdidas por especialidad


SELECT 
    INITCAP(em.nombre)                                        AS ESPECIALIDAD_MEDICA,
    COUNT(bc.id_bono)                                         AS CANTIDAD_BONOS,
    ROUND(SUM(bc.costo))                                      AS MONTO_PERDIDA,
    TO_CHAR(MIN(bc.fecha_bono), 'DD/MM/YYYY')                 AS FECHA_BONO,

    CASE 
        WHEN EXTRACT(YEAR FROM bc.fecha_bono) >= EXTRACT(YEAR FROM SYSDATE) - 1 
            THEN 'COBRABLE'
        ELSE 'INCOBRABLE'
    END                                                        AS ESTADO_DE_COBRO

FROM 
    BONO_CONSULTA bc
    INNER JOIN ESPECIALIDAD_MEDICA em 
        ON bc.esp_id = em.esp_id

WHERE 
    bc.id_bono IN (
        SELECT id_bono FROM BONO_CONSULTA
        MINUS
        SELECT id_bono FROM PAGOS
    )

GROUP BY 
    INITCAP(em.nombre),
    CASE 
        WHEN EXTRACT(YEAR FROM bc.fecha_bono) >= EXTRACT(YEAR FROM SYSDATE) - 1 
            THEN 'COBRABLE'
        ELSE 'INCOBRABLE'
    END

ORDER BY 
    ESPECIALIDAD_MEDICA ASC,
    ESTADO_DE_COBRO ASC;

-- CASO 3: Proyeccion presupuestaria

INSERT INTO CANT_BONOS_PACIENTES_ANNIO (
    ANNIO_CALCULO,
    PAC_RUN,
    DV_RUN,
    EDAD,
    CANTIDAD_BONOS,
    MONTO_TOTAL_BONOS,
    SISTEMA_SALUD
)
SELECT 
    EXTRACT(YEAR FROM SYSDATE)                                AS ANNIO_CALCULO,
    p.pac_run                                                 AS PAC_RUN,
    p.dv_run                                                  AS DV_RUN,
    ROUND(MONTHS_BETWEEN(SYSDATE, p.fecha_nacimiento) / 12)   AS EDAD,
    COUNT(bc.id_bono)                                         AS CANTIDAD_BONOS,
    NVL(ROUND(SUM(bc.costo)), 0)                              AS MONTO_TOTAL_BONOS,
    ss.descripcion                                            AS SISTEMA_SALUD

FROM 
    PACIENTE p

    INNER JOIN SALUD s 
        ON p.sal_id = s.sal_id

    INNER JOIN SISTEMA_SALUD ss 
        ON s.tipo_sal_id = ss.tipo_sal_id

    LEFT JOIN BONO_CONSULTA bc 
        ON p.pac_run = bc.pac_run
        AND EXTRACT(YEAR FROM bc.fecha_bono) = EXTRACT(YEAR FROM SYSDATE) - 1

WHERE 
    ss.tipo_sal_id IN ('F', 'P', 'FA')

GROUP BY 
    p.pac_run,
    p.dv_run,
    ROUND(MONTHS_BETWEEN(SYSDATE, p.fecha_nacimiento) / 12),
    ss.descripcion

HAVING 
    COUNT(bc.id_bono) <= (
        SELECT ROUND(AVG(cantidad_por_paciente))
        FROM (
            SELECT COUNT(*) AS cantidad_por_paciente
            FROM BONO_CONSULTA
            WHERE EXTRACT(YEAR FROM fecha_bono) = EXTRACT(YEAR FROM SYSDATE) - 1
            GROUP BY pac_run
        )
    )
ORDER BY 
    p.pac_run ASC;